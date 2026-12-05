import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Bluetooth

PanelWindow {
    id: popup

    property bool open: false
    property int anchorRightMargin: 10

    visible: open

    anchors {
        top: true
        right: true
    }

    margins {
        top: Theme.barHeight + 6
        right: Math.max(10, anchorRightMargin)
    }

    implicitWidth: 330
    implicitHeight: Math.min(480, contentCol.implicitHeight + 24)
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-bluetooth"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore

    HyprlandFocusGrab {
        active: popup.open
        windows: [popup]
        onCleared: popup.open = false
    }

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool btEnabled: adapter ? adapter.enabled : false
    readonly property bool btScanning: adapter ? adapter.discovering : false

    readonly property var sortedDevices: {
        const raw = Bluetooth.devices ? Bluetooth.devices.values : [];
        const list = [];
        for (let i = 0; i < raw.length; i++) {
            const d = raw[i];
            if (!d) continue;
            const label = d.name || d.deviceName || "";
            if (!d.connected && !d.paired && label.length === 0) continue;
            list.push(d);
        }
        list.sort((a, b) => {
            if (a.connected !== b.connected) return a.connected ? -1 : 1;
            if (a.paired !== b.paired) return a.paired ? -1 : 1;
            const an = (a.name || a.deviceName || a.address || "").toLowerCase();
            const bn = (b.name || b.deviceName || b.address || "").toLowerCase();
            return an.localeCompare(bn);
        });
        return list;
    }

    readonly property int connectedCount: {
        let c = 0;
        for (let i = 0; i < sortedDevices.length; i++) {
            if (sortedDevices[i].connected) c++;
        }
        return c;
    }

    function deviceGlyph(iconName) {
        const ic = (iconName || "").toLowerCase();
        if (ic.indexOf("headset") !== -1 || ic.indexOf("headphone") !== -1) return "󰋋";
        if (ic.indexOf("mouse") !== -1) return "󰍽";
        if (ic.indexOf("keyboard") !== -1) return "󰌌";
        if (ic.indexOf("audio") !== -1 || ic.indexOf("speaker") !== -1) return "󰓃";
        if (ic.indexOf("gaming") !== -1 || ic.indexOf("joystick") !== -1) return "󰊴";
        if (ic.indexOf("phone") !== -1) return "󰏲";
        return "󰂯";
    }

    function deviceStatus(dev) {
        if (!dev) return "";
        if (dev.pairing) return "Pairing...";
        if (dev.state === BluetoothDeviceState.Connecting) return "Connecting...";
        if (dev.state === BluetoothDeviceState.Disconnecting) return "Disconnecting...";
        if (dev.connected) {
            if (dev.batteryAvailable) return `${Math.round(dev.battery * 100)}%`;
            return "Connected";
        }
        if (dev.paired) return "Paired";
        return "Pair";
    }

    onOpenChanged: {
        if (!open && adapter && adapter.discovering) {
            adapter.discovering = false;
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        border.width: 1
        border.color: Theme.borderActive
        radius: Theme.radius

        Keys.onEscapePressed: popup.open = false

        ColumnLayout {
            id: contentCol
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
                    text: "BLUETOOTH"
                    color: Theme.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    font.bold: true
                }

                Item { Layout.fillWidth: true }

                // Scan toggle
                Rectangle {
                    visible: popup.btEnabled
                    Layout.preferredWidth: scanLabel.implicitWidth + 14
                    Layout.preferredHeight: 22
                    radius: Theme.radiusSm
                    color: popup.btScanning ? Theme.surfaceActive : (scanMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                    border.width: 1
                    border.color: popup.btScanning ? Theme.borderActive : Theme.border

                    Text {
                        id: scanLabel
                        anchors.centerIn: parent
                        text: popup.btScanning ? "Stop Scan" : "Scan"
                        color: popup.btScanning ? Theme.text : Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                    }

                    MouseArea {
                        id: scanMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (popup.adapter) popup.adapter.discovering = !popup.adapter.discovering;
                        }
                    }
                }

                // Power toggle
                Rectangle {
                    Layout.preferredWidth: powerLabel.implicitWidth + 14
                    Layout.preferredHeight: 22
                    radius: Theme.radiusSm
                    color: popup.btEnabled ? Theme.accent : Theme.surface
                    border.width: 1
                    border.color: popup.btEnabled ? Theme.accent : Theme.border

                    Text {
                        id: powerLabel
                        anchors.centerIn: parent
                        text: popup.btEnabled ? "BT ON" : "BT OFF"
                        color: popup.btEnabled ? Theme.accentText : Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                        font.bold: popup.btEnabled
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (popup.adapter) popup.adapter.enabled = !popup.adapter.enabled;
                        }
                    }
                }
            }

            // Off / Empty state
            Rectangle {
                Layout.fillWidth: true
                visible: !popup.btEnabled || popup.sortedDevices.length === 0
                implicitHeight: 42
                radius: Theme.radiusSm
                color: Theme.surface
                border.width: 1
                border.color: Theme.border

                Text {
                    anchors.centerIn: parent
                    text: !popup.adapter
                        ? "No Bluetooth adapter"
                        : (!popup.btEnabled
                            ? "Bluetooth is off"
                            : (popup.btScanning ? "Scanning for devices..." : "No devices — click Scan"))
                    color: Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSm
                }
            }

            // Device list
            ListView {
                Layout.fillWidth: true
                visible: popup.btEnabled && popup.sortedDevices.length > 0
                implicitHeight: Math.min(300, contentHeight)
                clip: true
                spacing: 4
                model: popup.sortedDevices

                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width
                    height: 36
                    radius: Theme.radiusSm
                    color: devMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.width: 1
                    border.color: modelData.connected ? Theme.ok : Theme.border

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 8
                        spacing: 8

                        Text {
                            text: popup.deviceGlyph(modelData.icon)
                            color: modelData.connected ? Theme.ok : Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                        }

                        Text {
                            text: modelData.name || modelData.deviceName || modelData.address
                            color: modelData.connected ? Theme.text : Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                            font.bold: modelData.connected
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            text: popup.deviceStatus(modelData)
                            color: modelData.connected ? Theme.ok : Theme.textDim
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                        }

                        // Forget button for paired disconnected devices
                        Rectangle {
                            visible: modelData.paired && !modelData.connected
                            Layout.preferredWidth: 18
                            Layout.preferredHeight: 18
                            radius: Theme.radiusSm
                            color: forgetMouse.containsMouse ? Theme.danger : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "×"
                                color: forgetMouse.containsMouse ? Theme.accentText : Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                            }

                            MouseArea {
                                id: forgetMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: modelData.forget()
                            }
                        }
                    }

                    MouseArea {
                        id: devMouse
                        anchors.fill: parent
                        anchors.rightMargin: (modelData.paired && !modelData.connected) ? 28 : 0
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (modelData.connected) {
                                modelData.disconnect();
                            } else if (modelData.paired) {
                                modelData.connect();
                            } else {
                                modelData.trusted = true;
                                modelData.pair();
                            }
                        }
                    }
                }
            }

            // Footer (Advanced TUI button)
            RowLayout {
                Layout.fillWidth: true
                Rectangle {
                    Layout.preferredWidth: btTuiLabel.implicitWidth + 14
                    Layout.preferredHeight: 24
                    radius: Theme.radiusSm
                    color: btTuiMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.width: 1
                    border.color: Theme.border
                    Text {
                        id: btTuiLabel
                        anchors.centerIn: parent
                        text: "bluetui"
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                    }
                    MouseArea {
                        id: btTuiMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            popup.open = false;
                            Quickshell.execDetached(["ghostty", "--class=com.pinaka.tui", "-e", "bluetui"]);
                        }
                    }
                }
                Item { Layout.fillWidth: true }
                Text {
                    visible: popup.btEnabled
                    text: popup.btScanning
                        ? "Scanning..."
                        : (popup.connectedCount > 0 ? `${popup.connectedCount} connected` : "Ready")
                    color: Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSm
                }
            }
        }
    }
}
