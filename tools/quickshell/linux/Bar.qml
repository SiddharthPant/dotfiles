import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Networking
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Widgets

PanelWindow {
    id: bar

    property int notificationCount: 0
    property bool notificationsDnd: false
    property bool notificationsOpen: false

    signal toggleNetworkPopup()
    signal toggleLauncher()
    signal toggleNotifications()
    signal toggleNotificationsDnd()

    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: Theme.barHeight
    color: Theme.bg

    // Track default audio sink so audio.volume and audio.muted stay live
    PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }

    SysStats {
        id: stats
    }

    readonly property var defaultSink: Pipewire.defaultAudioSink
    readonly property bool audioMuted: defaultSink && defaultSink.audio ? defaultSink.audio.muted : true
    readonly property int audioVolume: defaultSink && defaultSink.audio ? Math.round((defaultSink.audio.volume || 0) * 100) : 0

    readonly property var wiredDevice: {
        const devs = Networking.devices ? Networking.devices.values : [];
        for (let i = 0; i < devs.length; i++) {
            if (devs[i] && devs[i].type === DeviceType.Wired) return devs[i];
        }
        return null;
    }

    readonly property var wifiDevice: {
        const devs = Networking.devices ? Networking.devices.values : [];
        for (let i = 0; i < devs.length; i++) {
            if (devs[i] && devs[i].type === DeviceType.Wifi) return devs[i];
        }
        return null;
    }

    readonly property var activeWifiNetwork: {
        if (!wifiDevice || !wifiDevice.networks) return null;
        const nets = wifiDevice.networks.values;
        for (let i = 0; i < nets.length; i++) {
            if (nets[i] && nets[i].connected) return nets[i];
        }
        return null;
    }

    readonly property int btConnectedCount: {
        const devs = Bluetooth.devices ? Bluetooth.devices.values : [];
        let count = 0;
        for (let i = 0; i < devs.length; i++) {
            if (devs[i] && devs[i].connected) count++;
        }
        return count;
    }

    readonly property var numberedWorkspaces: {
        const all = Hyprland.workspaces ? Hyprland.workspaces.values : [];
        const list = [];
        for (let i = 0; i < all.length; i++) {
            if (all[i] && all[i].id > 0) list.push(all[i]);
        }
        list.sort((a, b) => a.id - b.id);
        return list;
    }

    // Bottom hairline divider
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: Theme.border
    }

    // Centered clock (stays dead-center on ultrawide regardless of left/right width)
    Text {
        id: clockLabel
        anchors.centerIn: parent
        color: Theme.text
        font.family: Theme.fontFamily
        font.pixelSize: Theme.fontSize
        font.bold: true

        Timer {
            interval: 1000
            running: true
            repeat: true
            triggeredOnStart: true
            onTriggered: clockLabel.text = Qt.formatDateTime(new Date(), "ddd dd MMM  HH:mm")
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        spacing: 8

        // Left: Workspaces + Active Window Title
        Row {
            spacing: 4
            Layout.alignment: Qt.AlignVCenter

            Repeater {
                model: bar.numberedWorkspaces
                Rectangle {
                    required property var modelData
                    width: 24
                    height: 22
                    radius: Theme.radiusSm
                    color: modelData.focused
                        ? Theme.accent
                        : (wsMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                    border.width: modelData.focused ? 0 : 1
                    border.color: modelData.urgent ? Theme.danger : Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: modelData.name
                        color: modelData.focused
                            ? Theme.accentText
                            : (modelData.urgent ? Theme.danger : Theme.textMuted)
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                        font.bold: modelData.focused
                    }

                    MouseArea {
                        id: wsMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: modelData.activate()
                        onWheel: wheel => {
                            if (wheel.angleDelta.y > 0) Hyprland.dispatch("workspace e-1");
                            else if (wheel.angleDelta.y < 0) Hyprland.dispatch("workspace e+1");
                        }
                    }
                }
            }
        }

        // Subtle separator
        Rectangle {
            visible: activeTitle.text.length > 0
            width: 1
            height: 12
            color: Theme.border
            Layout.alignment: Qt.AlignVCenter
        }

        // Active window title
        Text {
            id: activeTitle
            Layout.maximumWidth: 480
            Layout.alignment: Qt.AlignVCenter
            elide: Text.ElideRight
            text: Hyprland.activeToplevel ? (Hyprland.activeToplevel.title || "") : ""
            color: Theme.textMuted
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeSm
        }

        Item { Layout.fillWidth: true }

        // Right: System Tray + Stats + Audio + Bluetooth + Network
        Row {
            spacing: 6
            Layout.alignment: Qt.AlignVCenter

            // System Tray
            Row {
                spacing: 4
                anchors.verticalCenter: parent.verticalCenter
                visible: SystemTray.items.values.length > 0

                Repeater {
                    model: SystemTray.items
                    Rectangle {
                        required property var modelData
                        width: 24
                        height: 22
                        radius: Theme.radiusSm
                        color: trayMouse.containsMouse ? Theme.surfaceHover : "transparent"

                        IconImage {
                            anchors.centerIn: parent
                            width: 15
                            height: 15
                            source: modelData.icon
                        }

                        MouseArea {
                            id: trayMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton && modelData.hasMenu) {
                                    const pos = mapToItem(null, 0, height);
                                    modelData.display(bar, pos.x, pos.y);
                                } else if (mouse.button === Qt.MiddleButton) {
                                    modelData.secondaryActivate();
                                } else {
                                    if (modelData.onlyMenu && modelData.hasMenu) {
                                        const pos = mapToItem(null, 0, height);
                                        modelData.display(bar, pos.x, pos.y);
                                    } else {
                                        modelData.activate();
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // CPU / MEM / GPU compact pill
            Rectangle {
                height: 22
                width: statsText.implicitWidth + 14
                radius: Theme.radiusSm
                color: statsMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                border.width: 1
                border.color: Theme.border
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    id: statsText
                    anchors.centerIn: parent
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSm
                    color: Theme.textMuted
                    text: stats.hasGpu
                        ? `CPU ${stats.cpuPercent}%  MEM ${stats.memPercent}%  GPU ${stats.gpuPercent}% ${stats.gpuTemp}°`
                        : `CPU ${stats.cpuPercent}%  MEM ${stats.memPercent}%`
                }

                MouseArea {
                    id: statsMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            Quickshell.execDetached(["ghostty", "--class=com.pinaka.tui", "-e", "nvtop"]);
                        } else {
                            Quickshell.execDetached(["ghostty", "--class=com.pinaka.tui", "-e", "btop"]);
                        }
                    }
                }
            }

            // Audio pill (PipeWire)
            Rectangle {
                height: 22
                width: audioRow.implicitWidth + 14
                radius: Theme.radiusSm
                color: audioMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                border.width: 1
                border.color: bar.audioMuted ? Theme.danger : Theme.border
                anchors.verticalCenter: parent.verticalCenter

                Row {
                    id: audioRow
                    anchors.centerIn: parent
                    spacing: 5
                    Text {
                        text: bar.audioMuted ? "󰖁" : (bar.audioVolume > 50 ? "󰕾" : "󰖀")
                        color: bar.audioMuted ? Theme.danger : Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: bar.audioMuted ? "MUTE" : `${bar.audioVolume}%`
                        color: bar.audioMuted ? Theme.danger : Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: audioMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.MiddleButton || mouse.button === Qt.RightButton) {
                            if (bar.defaultSink && bar.defaultSink.audio) {
                                bar.defaultSink.audio.muted = !bar.defaultSink.audio.muted;
                            }
                        } else {
                            Quickshell.execDetached(["ghostty", "--class=com.pinaka.tui", "-e", "wiremix"]);
                        }
                    }
                    onWheel: wheel => {
                        if (!bar.defaultSink || !bar.defaultSink.audio) return;
                        const step = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                        bar.defaultSink.audio.volume = Math.max(0, Math.min(1.0, (bar.defaultSink.audio.volume || 0) + step));
                    }
                }
            }

            // Bluetooth pill
            Rectangle {
                height: 22
                width: btRow.implicitWidth + 14
                radius: Theme.radiusSm
                color: btMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                border.width: 1
                border.color: Theme.border
                anchors.verticalCenter: parent.verticalCenter

                readonly property bool btEnabled: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false

                Row {
                    id: btRow
                    anchors.centerIn: parent
                    spacing: 4
                    Text {
                        text: parent.parent.btEnabled ? "󰂯" : "󰂲"
                        color: parent.parent.btEnabled
                            ? (bar.btConnectedCount > 0 ? Theme.ok : Theme.text)
                            : Theme.textDim
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        visible: bar.btConnectedCount > 0
                        text: `${bar.btConnectedCount}`
                        color: Theme.ok
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: btMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            if (Bluetooth.defaultAdapter) {
                                Bluetooth.defaultAdapter.enabled = !Bluetooth.defaultAdapter.enabled;
                            }
                        } else {
                            Quickshell.execDetached(["ghostty", "--class=com.pinaka.tui", "-e", "bluetui"]);
                        }
                    }
                }
            }

            // Network pill (NetworkManager via Quickshell.Networking)
            Rectangle {
                height: 22
                width: netRow.implicitWidth + 14
                radius: Theme.radiusSm
                color: netMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                border.width: 1
                border.color: Theme.border
                anchors.verticalCenter: parent.verticalCenter

                readonly property bool wiredUp: bar.wiredDevice ? bar.wiredDevice.connected : false
                readonly property bool wifiUp: bar.activeWifiNetwork !== null

                Row {
                    id: netRow
                    anchors.centerIn: parent
                    spacing: 5
                    Text {
                        text: parent.parent.wiredUp ? "󰈀" : (parent.parent.wifiUp ? "󰖩" : "󰖪")
                        color: (parent.parent.wiredUp || parent.parent.wifiUp) ? Theme.ok : Theme.textDim
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: parent.parent.wiredUp
                            ? "ETH"
                            : (parent.parent.wifiUp ? bar.activeWifiNetwork.name : "OFF")
                        color: (parent.parent.wiredUp || parent.parent.wifiUp) ? Theme.text : Theme.textDim
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: netMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: bar.toggleNetworkPopup()
                }
            }

            // Notifications tray pill
            Rectangle {
                height: 22
                width: notifRow.implicitWidth + 14
                radius: Theme.radiusSm
                color: notifMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                border.width: 1
                border.color: bar.notificationsOpen
                    ? Theme.borderActive
                    : (bar.notificationsDnd ? Theme.warn : Theme.border)
                anchors.verticalCenter: parent.verticalCenter

                Row {
                    id: notifRow
                    anchors.centerIn: parent
                    spacing: 4
                    Text {
                        text: bar.notificationsDnd ? "󰂛" : (bar.notificationCount > 0 ? "󰂞" : "󰂚")
                        color: bar.notificationsDnd
                            ? Theme.warn
                            : (bar.notificationCount > 0 ? Theme.accent : Theme.textDim)
                        font.family: Theme.fontFamily
                        font.pixelSize: 13
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        visible: bar.notificationCount > 0
                        text: `${bar.notificationCount}`
                        color: bar.notificationsDnd ? Theme.warn : Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: notifMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            bar.toggleNotificationsDnd();
                        } else {
                            bar.toggleNotifications();
                        }
                    }
                }
            }
        }
    }
}
