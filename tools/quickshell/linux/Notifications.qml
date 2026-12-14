pragma ComponentBehavior: Bound
import QtQuick
import QtCore
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications

Scope {
    id: root
    reloadableId: "notificationCenter"

    property bool open: false
    property var mouse: null
    property alias dnd: prefs.dnd
    property var activeToasts: []
    property var toastDeadlines: ({})
    property int hoveredToastId: -1
    readonly property var timestamps: JSON.parse(prefs.savedTimes)

    PersistentProperties {
        id: prefs
        reloadableId: "notificationState"
        property bool dnd: false
        // JS objects belong to the old QML engine after reload.
        property string savedTimes: "{}"
    }

    Settings {
        id: mouseAlerts
        location: "file://" + Quickshell.statePath("mouse-battery.ini")
        property int lastWarning: 100
    }

    Connections {
        target: root.mouse
        function onReadingChanged() {
            root.checkBattery(root.mouse.reading);
        }
    }

    function checkBattery(reading) {
        const level = reading.battery;
        if (!reading.name || !(level > 0)) return;
        // Allow a one-point bounce at 10% without rearming the warning.
        if (reading.charging || level > 11) {
            mouseAlerts.lastWarning = 100;
            return;
        }
        if (![10, 5, 1].includes(level) || level >= mouseAlerts.lastWarning) return;
        mouseAlerts.lastWarning = level;
        Quickshell.execDetached(["notify-send", "-a", "Razer Mouse", "-i", "battery-empty",
                                 "-t", "4000", reading.name, `Battery is low (${level}%). Please charge your device`]);
    }

    // The widget polls more frequently than OpenRazer's repeating reminders.
    function isMouseReminder(n) {
        return n.appName === "OpenRazer" && n.body.startsWith("Battery is ")
            && (!mouse?.available || n.summary === mouse.deviceName);
    }

    property double lastSoundMs: 0
    property int calYear: new Date().getFullYear()
    property int calMonth: new Date().getMonth()
    SystemClock { id: clock; enabled: root.open }

    readonly property var history: server.trackedNotifications.values.filter(n => !n.transient).reverse()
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

    function activate(n, action = null) {
        if (!action) {
            open = false;
            action = n.actions.find(a => a.identifier === "default");
            focusFallback.sender = {
                app: n.appName.trim().toLowerCase(), desktop: n.desktopEntry.trim().toLowerCase(),
                summary: n.summary.trim().toLowerCase(), pid: Number(n.hints["sender-pid"])
            };
            Hyprland.refreshToplevels();
            focusFallback.restart();
        }

        // Quickshell dismisses non-resident notifications during invoke().
        const resident = n.resident;
        if (action) action.invoke();
        else if (!resident) n.dismiss();
        if (resident) hideToast(n);
    }

    // Give the app's default action a chance to activate its own window first.
    Timer {
        id: focusFallback
        property var sender
        interval: 120
        onTriggered: {
            const { app, desktop, summary, pid } = sender;
            sender = null;
            if (["color picker", "calculator", "hyprland", "notification"].includes(app)) return;
            const tokens = [app, desktop, summary].filter(t => t.length >= 3);
            if (app.includes("antigravity") || summary.includes("antigravity")) tokens.push("agy");
            let best = null, high = 0;
            for (const win of Hyprland.toplevels.values) {
                const info = win.lastIpcObject;
                const cls = (info.class || "").toLowerCase();
                const title = win.title.toLowerCase();
                let score = pid && pid === info.pid ? 100 : 0;
                if (desktop && (cls === desktop || cls.endsWith("." + desktop) || desktop.endsWith("." + cls))) score += 80;
                if (app && cls.includes(app)) score += 60;
                if (tokens.some(t => title.includes(t))) score += 40;
                if (score >= 60 && win.activated) return;
                if (score > high) {
                    best = win;
                    high = score;
                }
            }
            const addr = best?.lastIpcObject.address;
            if (best && !best.activated && /^0x[0-9a-f]+$/i.test(addr))
                Hyprland.dispatch(`hl.dsp.focus({ window = "address:${addr}" })`);
        }
    }

    onOpenChanged: if (open) {
        hideAllToasts();
        resetCalendarToToday();
    }
    onDndChanged: if (dnd) hideAllToasts()

    function toastDurationMs(n) {
        if (n.urgency === NotificationUrgency.Critical) return 7000;
        if (n.urgency === NotificationUrgency.Low) return 3000;
        // Quickshell 0.3.2 forwards the notification spec's milliseconds unchanged.
        return n.expireTimeout > 0 ? Math.max(2000, Math.min(6000, n.expireTimeout)) : 4500;
    }

    Timer {
        interval: 500
        running: root.activeToasts.length > 0
        repeat: true
        onTriggered: {
            const now = Date.now();
            for (const n of root.activeToasts) {
                if (n.id === root.hoveredToastId) root.toastDeadlines[n.id] = now + 1500;
                else if (now >= root.toastDeadlines[n.id]) root.hideToast(n);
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
            Quickshell.execDetached(["paplay", "--volume=65536", soundFile]);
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
            : "/usr/share/sounds/freedesktop/stereo/message.oga";
        Quickshell.execDetached(["paplay", "--volume=65536", file]);
    }

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        actionsSupported: true
        imageSupported: true
        extraHints: ["x-quickshell-color", "suppress-sound", "sound-file", "sound-name"]

        onNotification: n => {
            if ((n.transient && (n.lastGeneration || root.dnd || root.open))
                    || root.isMouseReminder(n)) {
                n.expire();
                return;
            }
            n.tracked = true;
            if (n.lastGeneration) return;

            if (!n.transient) {
                root.timestamps[n.id] = Qt.formatTime(new Date(), "h:mm AP");
                prefs.savedTimes = JSON.stringify(root.timestamps);
            }
            root.playNotificationSound(n);
            if (root.dnd || root.open) return;
            if (root.activeToasts.length === 5) root.hideToast(root.activeToasts[4]);
            root.toastDeadlines[n.id] = Date.now() + root.toastDurationMs(n);
            root.activeToasts = [n].concat(root.activeToasts);
        }
    }

    Connections {
        target: server.trackedNotifications
        function onObjectRemovedPre(n) {
            if (n.id in root.timestamps) {
                delete root.timestamps[n.id];
                prefs.savedTimes = JSON.stringify(root.timestamps);
            }
            root.removeToast(n);
        }
    }

    function removeToast(n) {
        if (!(n.id in toastDeadlines)) return;
        delete toastDeadlines[n.id];
        if (hoveredToastId === n.id) hoveredToastId = -1;
        activeToasts = activeToasts.filter(item => item !== n);
    }

    function hideToast(n) {
        if (n.transient) n.expire();
        else removeToast(n);
    }

    function hideAllToasts() {
        for (const n of activeToasts) hideToast(n);
    }

    function clearAll() {
        hideAllToasts();
        for (const n of history) n.dismiss();
    }

    component AlertCard: Rectangle {
        id: card
        required property bool toast
        required property var modelData
        readonly property string swatchColor: {
            const c = modelData.hints && modelData.hints["x-quickshell-color"];
            return (typeof c === "string" && /^#[0-9a-fA-F]{6}$/.test(c)) ? c : "";
        }
        readonly property var shownActions: modelData.actions.filter(a => a.text.trim())
        readonly property bool critical: modelData.urgency === NotificationUrgency.Critical

        height: cardBody.implicitHeight + (toast ? 20 : 18)
        radius: toast ? Theme.radius : Theme.radiusSm
        color: toast ? Theme.bg : cardMouse.containsMouse ? Theme.surfaceHover : Theme.surface
        border.width: 1
        border.color: critical ? Theme.danger : toast ? Theme.borderActive : Theme.border

        Rectangle {
            visible: card.toast || card.swatchColor.length > 0 || card.critical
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
            color: card.swatchColor || (card.critical ? Theme.danger
                : card.modelData.urgency === NotificationUrgency.Low ? Theme.textDim : Theme.accent)
        }

        MouseArea {
            id: cardMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | (card.toast ? Qt.RightButton : Qt.MiddleButton)
            cursorShape: Qt.PointingHandCursor
            onEntered: if (card.toast) root.hoveredToastId = card.modelData.id
            onExited: if (card.toast && root.hoveredToastId === card.modelData.id) root.hoveredToastId = -1
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) root.hideToast(card.modelData);
                else if (mouse.button === Qt.MiddleButton) card.modelData.dismiss();
                else root.activate(card.modelData);
            }
        }

        ColumnLayout {
            id: cardBody
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                topMargin: card.toast ? 10 : 9
                leftMargin: (card.toast || card.swatchColor || card.critical) ? 14 : 10
                rightMargin: 10
            }
            spacing: 4

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    textFormat: Text.PlainText
                    text: card.modelData.appName || "Notification"
                    color: Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                }

                Text {
                    visible: text.length > 0
                    text: card.toast ? "" : root.timestamps[card.modelData.id] || ""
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
                        onClicked: card.modelData.dismiss()
                    }
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Rectangle {
                    visible: card.swatchColor.length > 0
                    Layout.preferredWidth: card.toast ? 32 : 28
                    Layout.preferredHeight: card.toast ? 32 : 28
                    Layout.alignment: Qt.AlignVCenter
                    radius: Theme.radiusSm
                    color: card.swatchColor.length > 0 ? card.swatchColor : "transparent"
                    border.width: 1
                    border.color: Theme.borderActive
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3

                    Text {
                        visible: text.length > 0
                        textFormat: Text.PlainText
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
                        textFormat: Text.PlainText
                        text: card.modelData.body || ""
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                        wrapMode: Text.Wrap
                        maximumLineCount: card.toast ? 4 : 6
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
                        color: actMouse.containsMouse ? Theme.surfaceActive : card.toast ? Theme.surface : Theme.bg
                        border.width: 1
                        border.color: Theme.border

                        Text {
                            id: actLabel
                            anchors.centerIn: parent
                            textFormat: Text.PlainText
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
                            onClicked: root.activate(card.modelData, actBtn.modelData)
                        }
                    }
                }
            }
        }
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

        implicitWidth: 432
        implicitHeight: Theme.snapEven(toastCol.implicitHeight + 4)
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

                AlertCard { width: toastCol.width; toast: true }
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

        implicitWidth: 820
        implicitHeight: Math.min(580, Theme.snapEven(Math.max(clockCol.implicitHeight, root.count > 0 ? trayCol.implicitHeight : 0) + 32))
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
                            Layout.preferredWidth: dndLabel.implicitWidth + 16
                            Layout.preferredHeight: 28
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
                            Layout.preferredWidth: clearLabel.implicitWidth + 16
                            Layout.preferredHeight: 28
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

                        delegate: AlertCard { width: trayList.width; toast: false }
                    }
                }

                // Clean full-height vertical divider
                Rectangle {
                    Layout.preferredWidth: 1
                    Layout.fillHeight: true
                    color: Theme.border
                }

                // Right pane: Compact 12h Clock & Calendar (fixed 264px sidebar)
                ColumnLayout {
                    id: clockCol
                    Layout.preferredWidth: 264
                    Layout.minimumWidth: 264
                    Layout.maximumWidth: 264
                    Layout.fillWidth: false
                    Layout.alignment: Qt.AlignTop
                    spacing: 10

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
                                    text: Qt.formatTime(clock.date, "h:mm")
                                    color: Theme.text
                                    font.family: Theme.fontMono
                                    font.pixelSize: 26
                                    font.bold: true
                                }

                                Text {
                                    text: Qt.formatTime(clock.date, "ss AP")
                                    color: Theme.textMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: Theme.fontSizeSm
                                    Layout.alignment: Qt.AlignBottom
                                    Layout.bottomMargin: 4
                                }

                                Item { Layout.fillWidth: true }
                            }

                            Text {
                                text: Qt.formatDate(clock.date, "dddd, d MMMM yyyy")
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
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
                                    Layout.preferredWidth: 24
                                    Layout.preferredHeight: 24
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
                                    Layout.preferredWidth: 24
                                    Layout.preferredHeight: 24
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
                                        Layout.preferredHeight: 20

                                        Text {
                                            anchors.centerIn: parent
                                            text: parent.modelData
                                            color: Theme.textDim
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 11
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
                                        Layout.preferredHeight: 26
                                        radius: Theme.radiusSm
                                        color: dayCell.modelData.isToday ? Theme.accent : "transparent"

                                        Text {
                                            anchors.centerIn: parent
                                            text: `${dayCell.modelData.day}`
                                            color: dayCell.modelData.isToday
                                                ? Theme.accentText
                                                : (dayCell.modelData.inMonth ? Theme.text : Theme.textDim)
                                            font.family: Theme.fontMono
                                            font.pixelSize: 12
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
