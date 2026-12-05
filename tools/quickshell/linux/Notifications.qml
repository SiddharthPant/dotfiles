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
    property var timestamps: ({})

    readonly property var history: {
        const vals = server.trackedNotifications ? server.trackedNotifications.values : [];
        const list = [];
        for (let i = vals.length - 1; i >= 0; i--) {
            if (vals[i] && !vals[i].transient) list.push(vals[i]);
        }
        return list;
    }

    readonly property int count: root.history.length

    onOpenChanged: {
        if (open) {
            root.activeToasts = [];
        }
    }

    NotificationServer {
        id: server
        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        actionsSupported: true
        imageSupported: true
        extraHints: ["x-quickshell-color"]

        onNotification: notif => {
            if (root.dnd && notif.transient) {
                notif.expire();
                return;
            }

            notif.tracked = true;

            const nextTimes = Object.assign({}, root.timestamps);
            nextTimes[notif.id] = Qt.formatTime(new Date(), "HH:mm");
            root.timestamps = nextTimes;

            if (!root.dnd && !root.open) {
                const list = root.activeToasts.slice();
                list.unshift(notif);
                if (list.length > 5) list.pop();
                root.activeToasts = list;
            }
        }
    }

    function removeToast(notif) {
        root.activeToasts = root.activeToasts.filter(n => n !== notif);
    }

    function dismissNotification(notif) {
        if (!notif) return;
        root.removeToast(notif);
        notif.dismiss();
    }

    function clearAll() {
        root.activeToasts = [];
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

    // Transient pop-up toast stack (top-right)
    PanelWindow {
        id: toastWin
        visible: root.activeToasts.length > 0 && !root.open

        anchors {
            top: true
            right: true
        }

        margins {
            top: Theme.barHeight + 10
            right: 12
        }

        implicitWidth: 340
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

                    Timer {
                        id: expireTimer
                        running: !cardMouse.containsMouse && card.modelData.urgency !== NotificationUrgency.Critical
                        interval: {
                            if (card.modelData.expireTimeout > 0) return card.modelData.expireTimeout * 1000;
                            return card.modelData.urgency === NotificationUrgency.Low ? 3000 : 5000;
                        }
                        onTriggered: {
                            if (card.modelData.transient) {
                                card.modelData.expire();
                            }
                            root.removeToast(card.modelData);
                        }
                    }

                    // Left urgency accent bar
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
                        onClicked: mouse => {
                            if (mouse.button === Qt.RightButton) {
                                // Hide toast now, keep in notification tray
                                root.removeToast(card.modelData);
                            } else {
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
                            visible: card.modelData.actions && card.modelData.actions.length > 0
                            spacing: 6
                            Layout.topMargin: 4

                            Repeater {
                                model: card.modelData.actions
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

    // Persistent Notification Center / Tray dropdown
    PanelWindow {
        id: trayWin
        visible: root.open

        anchors {
            top: true
            right: true
        }

        margins {
            top: Theme.barHeight + 6
            right: 10
        }

        implicitWidth: 360
        implicitHeight: Math.min(560, trayCol.implicitHeight + 24)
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

            ColumnLayout {
                id: trayCol
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    margins: 12
                }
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
                        height: 18
                        width: Math.max(20, countPillText.implicitWidth + 10)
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
                        width: dndLabel.implicitWidth + 14
                        height: 22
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
                        width: clearLabel.implicitWidth + 14
                        height: 22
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

                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Theme.border
                }

                // Empty state
                Item {
                    visible: root.count === 0
                    Layout.fillWidth: true
                    implicitHeight: 72

                    Text {
                        anchors.centerIn: parent
                        text: root.dnd ? "Do Not Disturb — No notifications" : "No notifications"
                        color: Theme.textDim
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                    }
                }

                // Scrollable notification list
                ListView {
                    id: trayList
                    visible: root.count > 0
                    Layout.fillWidth: true
                    implicitHeight: Math.min(460, contentHeight)
                    clip: true
                    spacing: 6
                    boundsBehavior: Flickable.StopAtBounds
                    model: root.history

                    delegate: Rectangle {
                        id: trayCard
                        required property var modelData
                        readonly property string swatchColor: {
                            const c = modelData.hints && modelData.hints["x-quickshell-color"];
                            return (typeof c === "string" && /^#[0-9a-fA-F]{6}$/.test(c)) ? c : "";
                        }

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
                            width: 3
                            anchors {
                                top: parent.top
                                bottom: parent.bottom
                                left: parent.left
                                topMargin: 5
                                bottomMargin: 5
                                leftMargin: 3
                            }
                            radius: 2
                            color: trayCard.swatchColor.length > 0
                                ? trayCard.swatchColor
                                : (trayCard.modelData.urgency === NotificationUrgency.Critical
                                    ? Theme.danger
                                    : (trayCard.modelData.urgency === NotificationUrgency.Low ? Theme.textDim : Theme.accent))
                        }

                        MouseArea {
                            id: trayCardMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.MiddleButton
                            onClicked: root.dismissNotification(trayCard.modelData)
                        }

                        ColumnLayout {
                            id: trayCardBody
                            anchors {
                                top: parent.top
                                left: parent.left
                                right: parent.right
                                topMargin: 9
                                leftMargin: 13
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
                                    width: 18
                                    height: 18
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
                                visible: trayCard.modelData.actions && trayCard.modelData.actions.length > 0
                                spacing: 6
                                Layout.topMargin: 4

                                Repeater {
                                    model: trayCard.modelData.actions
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
        }
    }
}
