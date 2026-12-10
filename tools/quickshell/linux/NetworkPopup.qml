import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Networking

PanelWindow {
    id: popup

    property bool open: false
    property int anchorRightMargin: 10
    property var pendingNetwork: null
    property string errorText: ""

    visible: open

    anchors {
        top: true
        right: true
    }

    margins {
        top: Theme.barHeight + 6
        right: Theme.snapEven(Math.max(10, anchorRightMargin))
    }

    implicitWidth: 400
    implicitHeight: Math.min(560, Theme.snapEven(contentCol.implicitHeight + 28))
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-network"
    WlrLayershell.keyboardFocus: pendingNetwork ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore

    HyprlandFocusGrab {
        active: popup.open
        windows: [popup]
        onCleared: {
            popup.open = false;
            popup.pendingNetwork = null;
            popup.errorText = "";
        }
    }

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

    readonly property var sortedWifiNetworks: {
        if (!wifiDevice || !wifiDevice.networks) return [];
        const raw = wifiDevice.networks.values;
        const list = [];
        for (let i = 0; i < raw.length; i++) {
            if (raw[i] && raw[i].name && raw[i].name.length > 0) list.push(raw[i]);
        }
        list.sort((a, b) => {
            if (a.connected !== b.connected) return a.connected ? -1 : 1;
            if (a.known !== b.known) return a.known ? -1 : 1;
            return (b.signalStrength || 0) - (a.signalStrength || 0);
        });
        return list;
    }

    onOpenChanged: {
        if (open) {
            errorText = "";
            pendingNetwork = null;
            if (wifiDevice && Networking.wifiEnabled) {
                wifiDevice.scannerEnabled = true;
            }
        } else {
            if (wifiDevice) wifiDevice.scannerEnabled = false;
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        border.width: 1
        border.color: Theme.borderActive
        radius: Theme.radius

        Keys.onEscapePressed: {
            if (popup.pendingNetwork) {
                popup.pendingNetwork = null;
                pskInput.text = "";
            } else {
                popup.open = false;
            }
        }

        ColumnLayout {
            id: contentCol
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 14
            }
            spacing: 12

            // Header
            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "NETWORK"
                    color: Theme.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    font.bold: true
                }
                Item { Layout.fillWidth: true }
                // Wi-Fi toggle
                Rectangle {
                    Layout.preferredWidth: wifiToggleText.implicitWidth + 16
                    Layout.preferredHeight: 28
                    radius: Theme.radiusSm
                    color: Networking.wifiEnabled ? Theme.accent : Theme.surface
                    border.width: 1
                    border.color: Networking.wifiEnabled ? Theme.accent : Theme.border

                    Text {
                        id: wifiToggleText
                        anchors.centerIn: parent
                        text: Networking.wifiEnabled ? "Wi-Fi ON" : "Wi-Fi OFF"
                        color: Networking.wifiEnabled ? Theme.accentText : Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                        font.bold: Networking.wifiEnabled
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Networking.wifiEnabled = !Networking.wifiEnabled
                    }
                }
            }

            // Wired status card
            Rectangle {
                Layout.fillWidth: true
                visible: popup.wiredDevice !== null
                implicitHeight: 40
                radius: Theme.radiusSm
                color: Theme.surface
                border.width: 1
                border.color: Theme.border

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    Text {
                        text: "󰈀"
                        color: popup.wiredDevice && popup.wiredDevice.connected ? Theme.ok : Theme.textDim
                        font.family: Theme.fontFamily
                        font.pixelSize: 17
                    }
                    Text {
                        text: popup.wiredDevice ? popup.wiredDevice.name : "eth"
                        color: Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        text: popup.wiredDevice && popup.wiredDevice.connected
                            ? (popup.wiredDevice.linkSpeed > 0 ? `${popup.wiredDevice.linkSpeed} Mb/s` : "Connected")
                            : "Disconnected"
                        color: popup.wiredDevice && popup.wiredDevice.connected ? Theme.ok : Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                    }
                }
            }

            // Inline password prompt for secured unknown Wi-Fi
            Rectangle {
                Layout.fillWidth: true
                visible: popup.pendingNetwork !== null
                implicitHeight: pskCol.implicitHeight + 16
                radius: Theme.radiusSm
                color: Theme.surface
                border.width: 1
                border.color: Theme.borderActive

                ColumnLayout {
                    id: pskCol
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        margins: 8
                    }
                    spacing: 6

                    Text {
                        text: popup.pendingNetwork ? `Password for ${popup.pendingNetwork.name}` : ""
                        color: Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 34
                        radius: Theme.radiusSm
                        color: Theme.bg
                        border.width: 1
                        border.color: Theme.borderActive

                        TextInput {
                            id: pskInput
                            anchors.fill: parent
                            anchors.margins: 6
                            color: Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                            echoMode: TextInput.Password
                            clip: true
                            onAccepted: {
                                if (popup.pendingNetwork && text.length > 0) {
                                    popup.pendingNetwork.connectWithPsk(text);
                                    text = "";
                                    popup.pendingNetwork = null;
                                }
                            }
                            Keys.onEscapePressed: {
                                text = "";
                                popup.pendingNetwork = null;
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            Layout.preferredWidth: 68
                            Layout.preferredHeight: 28
                            radius: Theme.radiusSm
                            color: Theme.surfaceHover
                            Text {
                                anchors.centerIn: parent
                                text: "Cancel"
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSm
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    pskInput.text = "";
                                    popup.pendingNetwork = null;
                                }
                            }
                        }
                        Rectangle {
                            Layout.preferredWidth: 76
                            Layout.preferredHeight: 28
                            radius: Theme.radiusSm
                            color: Theme.accent
                            Text {
                                anchors.centerIn: parent
                                text: "Connect"
                                color: Theme.accentText
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSm
                                font.bold: true
                            }
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: pskInput.accepted()
                            }
                        }
                    }
                }
            }

            // Wi-Fi list
            ListView {
                Layout.fillWidth: true
                visible: Networking.wifiEnabled && popup.wifiDevice !== null
                implicitHeight: Math.min(340, contentHeight)
                clip: true
                spacing: 6
                model: popup.sortedWifiNetworks

                delegate: Rectangle {
                    required property var modelData
                    width: ListView.view.width
                    height: 38
                    radius: Theme.radiusSm
                    color: netItemMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.width: 1
                    border.color: modelData.connected ? Theme.ok : Theme.border

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 6

                        Text {
                            text: modelData.connected ? "●" : (modelData.security === WifiSecurityType.Open ? "○" : "󰌾")
                            color: modelData.connected ? Theme.ok : Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                        }

                        Text {
                            text: modelData.name
                            color: modelData.connected ? Theme.text : Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                            font.bold: modelData.connected
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            text: modelData.stateChanging
                                ? "..."
                                : `${Math.round((modelData.signalStrength || 0) * 100)}%`
                            color: Theme.textDim
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                        }
                    }

                    MouseArea {
                        id: netItemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (modelData.connected) {
                                modelData.disconnect();
                            } else if (modelData.known || modelData.security === WifiSecurityType.Open) {
                                modelData.connect();
                            } else {
                                popup.pendingNetwork = modelData;
                                pskInput.text = "";
                                pskInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }

            // Footer
            RowLayout {
                Layout.fillWidth: true
                Rectangle {
                    Layout.preferredWidth: netEditorLabel.implicitWidth + 16
                    Layout.preferredHeight: 28
                    radius: Theme.radiusSm
                    color: netEditorMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.width: 1
                    border.color: Theme.border
                    Text {
                        id: netEditorLabel
                        anchors.centerIn: parent
                        text: "Network Editor"
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                    }
                    MouseArea {
                        id: netEditorMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            popup.open = false;
                            Quickshell.execDetached(["nm-connection-editor"]);
                        }
                    }
                }
                Item { Layout.fillWidth: true }
                Text {
                    visible: popup.wifiDevice !== null && Networking.wifiEnabled
                    text: popup.wifiDevice && popup.wifiDevice.scannerEnabled ? "Scanning..." : "Ready"
                    color: Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSm
                }
            }
        }
    }
}
