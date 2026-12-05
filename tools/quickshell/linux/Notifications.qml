pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications

Item {
    id: root
    visible: false

    property bool open: false
    property bool dnd: false
    property var activeToasts: []
    property var toastDeadlines: ({})
    property int hoveredToastId: -1
    property var timestamps: ({})
    property double lastSoundMs: 0
    property int calYear: new Date().getFullYear()
    property int calMonth: new Date().getMonth()
    property string clockTimeText: Qt.formatTime(new Date(), "h:mm")
    property string clockSecAmPmText: Qt.formatTime(new Date(), "ss AP")
    property string clockDateText: Qt.formatDate(new Date(), "dddd, d MMMM yyyy")

    readonly property var history: {
        const vals = server.trackedNotifications ? server.trackedNotifications.values : [];
        const list = [];
        for (let i = vals.length - 1; i >= 0; i--) {
            if (vals[i] && !vals[i].transient) list.push(vals[i]);
        }
        return list;
    }

    readonly property int count: root.history.length

    readonly property var calendarDays: {
        const first = new Date(calYear, calMonth, 1);
        const startDow = first.getDay();
        const daysInMonth = new Date(calYear, calMonth + 1, 0).getDate();
        const prevMonthDays = new Date(calYear, calMonth, 0).getDate();
        const now = new Date();
        const todayY = now.getFullYear();
        const todayM = now.getMonth();
        const todayD = now.getDate();

        const cells = [];
        for (let i = startDow - 1; i >= 0; i--) {
            cells.push({ day: prevMonthDays - i, inMonth: false, isToday: false });
        }
        for (let d = 1; d <= daysInMonth; d++) {
            cells.push({
                day: d,
                inMonth: true,
                isToday: (calYear === todayY && calMonth === todayM && d === todayD)
            });
        }
        let nextDay = 1;
        while (cells.length < 42) {
            cells.push({ day: nextDay++, inMonth: false, isToday: false });
        }
        return cells;
    }

    function updateClockNow() {
        const now = new Date();
        root.clockTimeText = Qt.formatTime(now, "h:mm");
        root.clockSecAmPmText = Qt.formatTime(now, "ss AP");
        root.clockDateText = Qt.formatDate(now, "dddd, d MMMM yyyy");
    }

    function shiftMonth(delta) {
        const d = new Date(root.calYear, root.calMonth + delta, 1);
        root.calYear = d.getFullYear();
        root.calMonth = d.getMonth();
    }

    function resetCalendarToToday() {
        const now = new Date();
        root.calYear = now.getFullYear();
        root.calMonth = now.getMonth();
    }

    function visibleActions(notif) {
        if (!notif || !notif.actions) return [];
        const out = [];
        for (let i = 0; i < notif.actions.length; i++) {
            const act = notif.actions[i];
            if (act && act.text && act.text.trim().length > 0) {
                out.push(act);
            }
        }
        return out;
    }

    function defaultAction(notif) {
        if (!notif || !notif.actions) return null;
        for (let i = 0; i < notif.actions.length; i++) {
            const act = notif.actions[i];
            if (act && act.identifier === "default") return act;
        }
        return null;
    }

    function activateNotification(notif, closeTray) {
        if (!notif) return;
        const defAct = root.defaultAction(notif);
        const appName = (notif.appName || "").trim();
        const desktopEntry = (notif.desktopEntry || "").trim();
        const summary = (notif.summary || "").trim();
        const senderPid = (notif.hints && notif.hints["sender-pid"]) ? String(notif.hints["sender-pid"]) : "";

        if (closeTray) root.open = false;
        if (defAct) defAct.invoke();

        // Fallback: if xdg-activation didn't switch focus (or app has no default action),
        // locate the matching Hyprland client and focus it across workspaces.
        Quickshell.execDetached([
            "python3", "-c",
            "import json, os, subprocess, sys, time\n" +
            "app, desk, summary, spid, had_def = sys.argv[1:6]\n" +
            "if had_def == '1':\n" +
            "  time.sleep(0.12)\n" +
            "try:\n" +
            "  clients = json.loads(subprocess.check_output(['hyprctl', 'clients', '-j'], text=True))\n" +
            "  active = json.loads(subprocess.check_output(['hyprctl', 'activewindow', '-j'], text=True))\n" +
            "except Exception:\n" +
            "  sys.exit(0)\n" +
            "al, dl, sl = app.lower(), desk.lower(), summary.lower()\n" +
            "if al in ('color picker', 'calculator', 'hyprland', 'notification'): sys.exit(0)\n" +
            "ancestors = set()\n" +
            "if spid.isdigit():\n" +
            "  cur = int(spid)\n" +
            "  for _ in range(16):\n" +
            "    if cur <= 1 or cur in ancestors: break\n" +
            "    ancestors.add(cur)\n" +
            "    try:\n" +
            "      s = open(f'/proc/{cur}/stat').read()\n" +
            "      cur = int(s[s.rfind(')')+2:].split()[1])\n" +
            "    except Exception:\n" +
            "      break\n" +
            "tokens = [t for t in [al, dl, sl] if t]\n" +
            "if 'antigravity' in al or 'antigravity' in sl:\n" +
            "  tokens.append('agy')\n" +
            "def score(c):\n" +
            "  cls = (c.get('class') or '').lower()\n" +
            "  title = (c.get('title') or '').lower()\n" +
            "  pid = c.get('pid') or 0\n" +
            "  sc = 0\n" +
            "  if pid in ancestors: sc += 100\n" +
            "  if dl and (cls == dl or cls.endswith('.' + dl) or dl.endswith('.' + cls)): sc += 80\n" +
            "  if al and (cls == al or al in cls): sc += 60\n" +
            "  for t in tokens:\n" +
            "    if len(t) >= 3 and t in title: sc += 40\n" +
            "  return sc\n" +
            "if had_def == '1' and score(active) >= 60:\n" +
            "  sys.exit(0)\n" +
            "best = max(clients, key=score, default=None)\n" +
            "if best and score(best) >= 40 and best.get('address'):\n" +
            "  subprocess.run(['hyprctl', 'dispatch', 'focuswindow', 'address:' + best['address']], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)\n",
            appName, desktopEntry, summary, senderPid, defAct ? "1" : "0"
        ]);
    }

    Timer {
        interval: 1000
        running: root.open
        repeat: true
        triggeredOnStart: true
        onTriggered: root.updateClockNow()
    }

    onOpenChanged: {
        if (open) {
            root.activeToasts = [];
            root.toastDeadlines = ({});
            root.hoveredToastId = -1;
            root.resetCalendarToToday();
            root.updateClockNow();
        }
    }

    function toastDurationMs(notif) {
        if (!notif) return 4500;
        if (notif.urgency === NotificationUrgency.Critical) return 7000;
        if (notif.urgency === NotificationUrgency.Low) return 3000;
        if (notif.expireTimeout > 0) {
            return Math.max(2000, Math.min(6000, Math.round(notif.expireTimeout * 1000)));
        }
        return 4500;
    }

    Timer {
        id: toastExpiryTick
        interval: 500
        running: root.activeToasts.length > 0 && !root.open
        repeat: true
        onTriggered: {
            const now = Date.now();
            const kept = [];
            const nextDeadlines = Object.assign({}, root.toastDeadlines);
            let changed = false;

            for (let i = 0; i < root.activeToasts.length; i++) {
                const n = root.activeToasts[i];
                if (!n) {
                    changed = true;
                    continue;
                }
                if (n.id === root.hoveredToastId) {
                    // Hold toast while mouse hovers over it
                    nextDeadlines[n.id] = now + 1500;
                    kept.push(n);
                    continue;
                }
                const deadline = nextDeadlines[n.id] || 0;
                if (deadline > 0 && now >= deadline) {
                    changed = true;
                    delete nextDeadlines[n.id];
                    if (n.transient) {
                        n.expire();
                    }
                } else {
                    kept.push(n);
                }
            }

            if (changed) {
                root.toastDeadlines = nextDeadlines;
                root.activeToasts = kept;
            }
        }
    }

    function playNotificationSound(notif) {
        if (!notif || root.dnd) return;
        if (notif.urgency === NotificationUrgency.Low) return;

        const hints = notif.hints || ({});
        if (hints["suppress-sound"] === true || hints["suppress-sound"] === 1) return;

        const now = Date.now();
        if (now - root.lastSoundMs < 400) return;
        root.lastSoundMs = now;

        const soundFile = (typeof hints["sound-file"] === "string" && hints["sound-file"].length > 0)
            ? hints["sound-file"]
            : "";
        if (soundFile.length > 0) {
            Quickshell.execDetached(["paplay", "--volume=42000", soundFile]);
            return;
        }

        const soundName = (typeof hints["sound-name"] === "string" && hints["sound-name"].length > 0)
            ? hints["sound-name"]
            : "";
        if (soundName.length > 0) {
            Quickshell.execDetached(["canberra-gtk-play", "-i", soundName]);
            return;
        }

        const isCritical = notif.urgency === NotificationUrgency.Critical;
        const file = isCritical
            ? "/usr/share/sounds/freedesktop/stereo/dialog-warning.oga"
            : "/usr/share/sounds/freedesktop/stereo/message-new-instant.oga";
        const vol = isCritical ? "--volume=49152" : "--volume=39321";
        Quickshell.execDetached(["paplay", vol, file]);
    }

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        actionsSupported: true
        imageSupported: true
        extraHints: ["x-quickshell-color", "suppress-sound", "sound-file", "sound-name"]

        onNotification: notif => {
            if (root.dnd && notif.transient) {
                notif.expire();
                return;
            }

            notif.tracked = true;

            const nextTimes = Object.assign({}, root.timestamps);
            nextTimes[notif.id] = Qt.formatTime(new Date(), "h:mm AP");
            root.timestamps = nextTimes;

            root.playNotificationSound(notif);

            if (!root.dnd && !root.open) {
                const nextDeadlines = Object.assign({}, root.toastDeadlines);
                nextDeadlines[notif.id] = Date.now() + root.toastDurationMs(notif);
                root.toastDeadlines = nextDeadlines;

                const list = root.activeToasts.filter(n => n && n.id !== notif.id);
                list.unshift(notif);
                if (list.length > 5) {
                    const dropped = list.pop();
                    if (dropped) delete nextDeadlines[dropped.id];
                }
                root.activeToasts = list;
            }
        }
    }

    function removeToast(notif) {
        if (notif) {
            const nextDeadlines = Object.assign({}, root.toastDeadlines);
            delete nextDeadlines[notif.id];
            root.toastDeadlines = nextDeadlines;
            if (root.hoveredToastId === notif.id) root.hoveredToastId = -1;
        }
        root.activeToasts = root.activeToasts.filter(n => n !== notif);
    }

    function dismissNotification(notif) {
        if (!notif) return;
        root.removeToast(notif);
        notif.dismiss();
    }

    function clearAll() {
        root.activeToasts = [];
        root.toastDeadlines = ({});
        root.hoveredToastId = -1;
        const list = root.history.slice();
        for (let i = 0; i < list.length; i++) {
            if (list[i]) list[i].dismiss();
        }
        root.timestamps = ({});
    }

    function timeFor(notif) {
        if (!notif) return "";
        return root.timestamps[notif.id] || "";
    }

    // Transient pop-up toast stack (centered below top bar)
    PanelWindow {
        id: toastWin
        visible: root.activeToasts.length > 0 && !root.open

        anchors {
            top: true
        }

        margins {
            top: Theme.barHeight + 8
        }

        implicitWidth: 380
        implicitHeight: toastCol.implicitHeight + 4
        color: "transparent"

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-notifications"
        exclusionMode: ExclusionMode.Ignore

        Column {
            id: toastCol
            width: parent.width
            spacing: 8

            Repeater {
                model: root.activeToasts

                Rectangle {
                    id: card
                    required property var modelData
                    readonly property string swatchColor: {
                        const c = modelData.hints && modelData.hints["x-quickshell-color"];
                        return (typeof c === "string" && /^#[0-9a-fA-F]{6}$/.test(c)) ? c : "";
                    }
                    readonly property var shownActions: root.visibleActions(modelData)

                    width: toastCol.width
                    height: cardBody.implicitHeight + 20
                    radius: Theme.radius
                    color: Theme.bg
                    border.width: 1
                    border.color: modelData.urgency === NotificationUrgency.Critical
                        ? Theme.danger
                        : Theme.borderActive

                    Connections {
                        target: card.modelData
                        function onClosed() {
                            root.removeToast(card.modelData);
                        }
                    }

                    // Left urgency / swatch accent bar
                    Rectangle {
                        width: 3
                        anchors {
                            top: parent.top
                            bottom: parent.bottom
                            left: parent.left
                            topMargin: 6
                            bottomMargin: 6
                            leftMargin: 3
                        }
                        radius: 2
                        color: card.swatchColor.length > 0
                            ? card.swatchColor
                            : (card.modelData.urgency === NotificationUrgency.Critical
                                ? Theme.danger
                                : (card.modelData.urgency === NotificationUrgency.Low ? Theme.textDim : Theme.accent))
                    }

                    MouseArea {
                        id: cardMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        cursorShape: Qt.PointingHandCursor
                        onEntered: root.hoveredToastId = card.modelData.id
                        onExited: {
                            if (root.hoveredToastId === card.modelData.id) root.hoveredToastId = -1;
                        }
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton) {
                                root.removeToast(card.modelData);
                            } else {
                                root.activateNotification(card.modelData, false);
                                root.dismissNotification(card.modelData);
                            }
                        }
                    }

                    ColumnLayout {
                        id: cardBody
                        anchors {
                            top: parent.top
                            left: parent.left
                            right: parent.right
                            topMargin: 10
                            leftMargin: 14
                            rightMargin: 12
                        }
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: card.modelData.appName || "Notification"
                                color: Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                            Text {
                                text: "×"
                                color: Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                visible: card.swatchColor.length > 0
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 32
                                Layout.alignment: Qt.AlignVCenter
                                radius: Theme.radiusSm
                                color: card.swatchColor.length > 0 ? card.swatchColor : "transparent"
                                border.width: 1
                                border.color: Theme.borderActive
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                Text {
                                    visible: text.length > 0
                                    text: card.modelData.summary || ""
                                    color: Theme.text
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSize
                                    font.bold: true
                                    wrapMode: Text.Wrap
                                    Layout.fillWidth: true
                                }

                                Text {
                                    visible: text.length > 0
                                    text: card.modelData.body || ""
                                    color: Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSm
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 4
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }
                        }

                        Row {
                            visible: card.shownActions.length > 0
                            spacing: 6
                            Layout.topMargin: 4

                            Repeater {
                                model: card.shownActions
                                Rectangle {
                                    id: actBtn
                                    required property var modelData
                                    height: 22
                                    width: actLabel.implicitWidth + 14
                                    radius: Theme.radiusSm
                                    color: actMouse.containsMouse ? Theme.surfaceActive : Theme.surface
                                    border.width: 1
                                    border.color: Theme.border

                                    Text {
                                        id: actLabel
                                        anchors.centerIn: parent
                                        text: actBtn.modelData.text
                                        color: Theme.text
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSizeSm
                                    }

                                    MouseArea {
                                        id: actMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            actBtn.modelData.invoke();
                                            root.removeToast(card.modelData);
                                            if (!card.modelData.resident) {
                                                card.modelData.dismiss();
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // Persistent Centered Clock + Calendar + Notification Center dropdown
    PanelWindow {
        id: trayWin
        visible: root.open

        anchors {
            top: true
        }

        margins {
            top: Theme.barHeight + 6
        }

        implicitWidth: 720
        implicitHeight: Math.min(520, Math.max(clockCol.implicitHeight, root.count > 0 ? trayCol.implicitHeight : 0) + 28)
        color: "transparent"

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-notifications-tray"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
        exclusionMode: ExclusionMode.Ignore

        HyprlandFocusGrab {
            active: root.open
            windows: [trayWin]
            onCleared: root.open = false
        }

        Rectangle {
            anchors.fill: parent
            focus: root.open
            color: Theme.bg
            border.width: 1
            border.color: Theme.borderActive
            radius: Theme.radius

            Keys.onEscapePressed: root.open = false

            RowLayout {
                id: mainRow
                anchors.fill: parent
                anchors.margins: 14
                spacing: 14

                // Left pane: Notifications
                ColumnLayout {
                    id: trayCol
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    spacing: 10

                    // Header
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            text: "NOTIFICATIONS"
                            color: Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            font.bold: true
                        }

                        Rectangle {
                            visible: root.count > 0
                            Layout.preferredHeight: 18
                            Layout.preferredWidth: Math.max(20, countPillText.implicitWidth + 10)
                            radius: Theme.radiusSm
                            color: Theme.surface
                            border.width: 1
                            border.color: Theme.border

                            Text {
                                id: countPillText
                                anchors.centerIn: parent
                                text: `${root.count}`
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.bold: true
                            }
                        }

                        Item { Layout.fillWidth: true }

                        // Do Not Disturb toggle
                        Rectangle {
                            Layout.preferredWidth: dndLabel.implicitWidth + 14
                            Layout.preferredHeight: 22
                            radius: Theme.radiusSm
                            color: dndMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                            border.width: 1
                            border.color: root.dnd ? Theme.warn : Theme.border

                            Text {
                                id: dndLabel
                                anchors.centerIn: parent
                                text: root.dnd ? "󰂛 DND" : "󰂚 DND"
                                color: root.dnd ? Theme.warn : Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSm
                            }

                            MouseArea {
                                id: dndMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.dnd = !root.dnd
                            }
                        }

                        // Clear all button
                        Rectangle {
                            visible: root.count > 0
                            Layout.preferredWidth: clearLabel.implicitWidth + 14
                            Layout.preferredHeight: 22
                            radius: Theme.radiusSm
                            color: clearMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                            border.width: 1
                            border.color: clearMouse.containsMouse ? Theme.danger : Theme.border

                            Text {
                                id: clearLabel
                                anchors.centerIn: parent
                                text: "Clear"
                                color: clearMouse.containsMouse ? Theme.danger : Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSm
                            }

                            MouseArea {
                                id: clearMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.clearAll()
                            }
                        }
                    }

                    // Empty state card
                    Rectangle {
                        visible: root.count === 0
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        radius: Theme.radiusSm
                        color: Theme.surface
                        border.width: 1
                        border.color: Theme.border

                        Column {
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: root.dnd ? "󰂛" : "󰂚"
                                color: root.dnd ? Theme.warn : Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: 22
                            }

                            Text {
                                anchors.horizontalCenter: parent.horizontalCenter
                                text: root.dnd ? "Do Not Disturb" : "No notifications"
                                color: Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSm
                            }
                        }
                    }

                    // Scrollable notification list
                    ListView {
                        id: trayList
                        visible: root.count > 0
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        implicitHeight: Math.min(440, contentHeight)
                        clip: true
                        spacing: 8
                        boundsBehavior: Flickable.StopAtBounds
                        model: root.history

                        delegate: Rectangle {
                            id: trayCard
                            required property var modelData
                            readonly property string swatchColor: {
                                const c = modelData.hints && modelData.hints["x-quickshell-color"];
                                return (typeof c === "string" && /^#[0-9a-fA-F]{6}$/.test(c)) ? c : "";
                            }
                            readonly property var shownActions: root.visibleActions(modelData)

                            width: trayList.width
                            height: trayCardBody.implicitHeight + 18
                            radius: Theme.radiusSm
                            color: trayCardMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                            border.width: 1
                            border.color: modelData.urgency === NotificationUrgency.Critical
                                ? Theme.danger
                                : Theme.border

                            // Left urgency / swatch accent bar
                            Rectangle {
                                visible: trayCard.swatchColor.length > 0 || trayCard.modelData.urgency === NotificationUrgency.Critical
                                width: 3
                                anchors {
                                    top: parent.top
                                    bottom: parent.bottom
                                    left: parent.left
                                    topMargin: 6
                                    bottomMargin: 6
                                    leftMargin: 3
                                }
                                radius: 2
                                color: trayCard.swatchColor.length > 0
                                    ? trayCard.swatchColor
                                    : Theme.danger
                            }

                            MouseArea {
                                id: trayCardMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                cursorShape: Qt.PointingHandCursor
                                onClicked: mouse => {
                                    if (mouse.button === Qt.MiddleButton) {
                                        root.dismissNotification(trayCard.modelData);
                                    } else {
                                        root.activateNotification(trayCard.modelData, true);
                                        if (!trayCard.modelData.resident) {
                                            root.dismissNotification(trayCard.modelData);
                                        }
                                    }
                                }
                            }

                            ColumnLayout {
                                id: trayCardBody
                                anchors {
                                    top: parent.top
                                    left: parent.left
                                    right: parent.right
                                    topMargin: 9
                                    leftMargin: (trayCard.swatchColor.length > 0 || trayCard.modelData.urgency === NotificationUrgency.Critical) ? 13 : 10
                                    rightMargin: 10
                                }
                                spacing: 4

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 6

                                    Text {
                                        text: trayCard.modelData.appName || "Notification"
                                        color: Theme.textDim
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 10
                                        Layout.fillWidth: true
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        visible: text.length > 0
                                        text: root.timeFor(trayCard.modelData)
                                        color: Theme.textDim
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 10
                                    }

                                    Rectangle {
                                        Layout.preferredWidth: 18
                                        Layout.preferredHeight: 18
                                        radius: Theme.radiusSm
                                        color: dismissMouse.containsMouse ? Theme.surfaceActive : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: "×"
                                            color: dismissMouse.containsMouse ? Theme.text : Theme.textDim
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 12
                                        }

                                        MouseArea {
                                            id: dismissMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.dismissNotification(trayCard.modelData)
                                        }
                                    }
                                }

                                RowLayout {
                                    Layout.fillWidth: true
                                    spacing: 10

                                    Rectangle {
                                        visible: trayCard.swatchColor.length > 0
                                        Layout.preferredWidth: 28
                                        Layout.preferredHeight: 28
                                        Layout.alignment: Qt.AlignVCenter
                                        radius: Theme.radiusSm
                                        color: trayCard.swatchColor.length > 0 ? trayCard.swatchColor : "transparent"
                                        border.width: 1
                                        border.color: Theme.borderActive
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 3

                                        Text {
                                            visible: text.length > 0
                                            text: trayCard.modelData.summary || ""
                                            color: Theme.text
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontSize
                                            font.bold: true
                                            wrapMode: Text.Wrap
                                            Layout.fillWidth: true
                                        }

                                        Text {
                                            visible: text.length > 0
                                            text: trayCard.modelData.body || ""
                                            color: Theme.textMuted
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontSizeSm
                                            wrapMode: Text.Wrap
                                            maximumLineCount: 6
                                            elide: Text.ElideRight
                                            Layout.fillWidth: true
                                        }
                                    }
                                }

                                Row {
                                    visible: trayCard.shownActions.length > 0
                                    spacing: 6
                                    Layout.topMargin: 4

                                    Repeater {
                                        model: trayCard.shownActions
                                        Rectangle {
                                            id: trayActBtn
                                            required property var modelData
                                            height: 22
                                            width: trayActLabel.implicitWidth + 14
                                            radius: Theme.radiusSm
                                            color: trayActMouse.containsMouse ? Theme.surfaceActive : Theme.bg
                                            border.width: 1
                                            border.color: Theme.border

                                            Text {
                                                id: trayActLabel
                                                anchors.centerIn: parent
                                                text: trayActBtn.modelData.text
                                                color: Theme.text
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Theme.fontSizeSm
                                            }

                                            MouseArea {
                                                id: trayActMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    trayActBtn.modelData.invoke();
                                                    if (!trayCard.modelData.resident) {
                                                        root.dismissNotification(trayCard.modelData);
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Clean full-height vertical divider
                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.fillHeight: true
                    color: Theme.border
                }

                // Right pane: Compact 12h Clock & Calendar (fixed 224px sidebar)
                ColumnLayout {
                    id: clockCol
                    Layout.preferredWidth: 224
                    Layout.minimumWidth: 224
                    Layout.maximumWidth: 224
                    Layout.fillWidth: false
                    Layout.alignment: Qt.AlignTop
                    spacing: 8

                    // Clock header card
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: clockHeaderCol.implicitHeight + 16
                        implicitHeight: clockHeaderCol.implicitHeight + 16
                        radius: Theme.radiusSm
                        color: Theme.surface
                        border.width: 1
                        border.color: Theme.border

                        ColumnLayout {
                            id: clockHeaderCol
                            anchors {
                                top: parent.top
                                left: parent.left
                                right: parent.right
                                margins: 8
                            }
                            spacing: 2

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 5

                                Text {
                                    text: root.clockTimeText
                                    color: Theme.text
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 22
                                    font.bold: true
                                }

                                Text {
                                    text: root.clockSecAmPmText
                                    color: Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSm
                                    Layout.alignment: Qt.AlignBottom
                                    Layout.bottomMargin: 3
                                }

                                Item { Layout.fillWidth: true }
                            }

                            Text {
                                text: root.clockDateText
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }
                        }
                    }

                    // Compact calendar card with integrated header & uniform 7-col GridLayout
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: calCardCol.implicitHeight + 14
                        implicitHeight: calCardCol.implicitHeight + 14
                        radius: Theme.radiusSm
                        color: Theme.surface
                        border.width: 1
                        border.color: Theme.border

                        ColumnLayout {
                            id: calCardCol
                            anchors {
                                top: parent.top
                                left: parent.left
                                right: parent.right
                                margins: 7
                            }
                            spacing: 6

                            // Month navigation header
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                Rectangle {
                                    Layout.preferredWidth: 20
                                    Layout.preferredHeight: 20
                                    radius: Theme.radiusSm
                                    color: prevMonthMouse.containsMouse ? Theme.surfaceHover : Theme.bg
                                    border.width: 1
                                    border.color: Theme.border

                                    Text {
                                        anchors.centerIn: parent
                                        text: "‹"
                                        color: Theme.text
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 13
                                    }

                                    MouseArea {
                                        id: prevMonthMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.shiftMonth(-1)
                                    }
                                }

                                Item {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 20

                                    Text {
                                        anchors.centerIn: parent
                                        text: Qt.formatDate(new Date(root.calYear, root.calMonth, 1), "MMM yyyy")
                                        color: Theme.text
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSizeSm
                                        font.bold: true
                                    }

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.resetCalendarToToday()
                                    }
                                }

                                Rectangle {
                                    Layout.preferredWidth: 20
                                    Layout.preferredHeight: 20
                                    radius: Theme.radiusSm
                                    color: nextMonthMouse.containsMouse ? Theme.surfaceHover : Theme.bg
                                    border.width: 1
                                    border.color: Theme.border

                                    Text {
                                        anchors.centerIn: parent
                                        text: "›"
                                        color: Theme.text
                                        font.family: Theme.fontFamily
                                        font.pixelSize: 13
                                    }

                                    MouseArea {
                                        id: nextMonthMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.shiftMonth(1)
                                    }
                                }
                            }

                            // Full-width internal divider
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                color: Theme.border
                            }

                            // Uniform 7-column weekday + day grid
                            GridLayout {
                                Layout.fillWidth: true
                                columns: 7
                                rowSpacing: 2
                                columnSpacing: 2

                                Repeater {
                                    model: ["Su", "Mo", "Tu", "We", "Th", "Fr", "Sa"]
                                    Item {
                                        required property string modelData
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 16

                                        Text {
                                            anchors.centerIn: parent
                                            text: parent.modelData
                                            color: Theme.textDim
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 9
                                            font.bold: true
                                        }
                                    }
                                }

                                Repeater {
                                    model: root.calendarDays
                                    Rectangle {
                                        id: dayCell
                                        required property var modelData
                                        Layout.fillWidth: true
                                        Layout.preferredHeight: 21
                                        radius: Theme.radiusSm
                                        color: dayCell.modelData.isToday ? Theme.accent : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: `${dayCell.modelData.day}`
                                            color: dayCell.modelData.isToday
                                                ? Theme.accentText
                                                : (dayCell.modelData.inMonth ? Theme.text : Theme.textDim)
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 10
                                            font.bold: dayCell.modelData.isToday
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
