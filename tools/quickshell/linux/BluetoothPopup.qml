import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Services.UPower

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
        right: Theme.snapEven(Math.max(10, anchorRightMargin))
    }

    implicitWidth: 400
    implicitHeight: Math.min(560, Theme.snapEven(contentCol.implicitHeight + 28))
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
    property bool ownsScan: false
    property var signalLevels: ({})
    property string pendingPath: ""
    property string pendingStatus: ""
    property BluetoothDevice failedLink: null
    property string errorText: ""

    // Discovering is shared by all clients, but StopDiscovery is per client.
    function stopScan() {
        if (ownsScan && btScanning) {
            ownsScan = false;
            adapter.discovering = false;
        }
    }

    onOpenChanged: if (!open) stopScan()
    onBtScanningChanged: {
        if (!btScanning) ownsScan = false;
        else if (!open) stopScan();
    }
    onBtEnabledChanged: if (!btEnabled) ownsScan = false

    // Quickshell 0.3.2 doesn't expose Device1.RSSI. Read all devices in one call.
    Timer {
        id: signalTimer
        interval: 1500
        repeat: true
        triggeredOnStart: true
        running: popup.open && popup.btEnabled && popup.btScanning
        onTriggered: if (!signalRead.running) signalRead.running = true
        onRunningChanged: if (!running) popup.signalLevels = {}
    }

    Process {
        id: signalRead
        command: ["busctl", "--system", "--json=short", "--timeout=2s", "call",
                  "org.bluez", "/", "org.freedesktop.DBus.ObjectManager", "GetManagedObjects"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!signalTimer.running) return;
                const levels = {};
                try {
                    const objects = JSON.parse(this.text).data[0];
                    for (const path in objects) {
                        const rssi = objects[path]["org.bluez.Device1"]?.RSSI?.data;
                        if (Number.isFinite(rssi) && rssi < 0) levels[path] = rssi;
                    }
                } catch (e) {
                    // A stopped Bluetooth service can return an empty response.
                }
                popup.signalLevels = levels;
            }
        }
    }

    function batteryPercent(dev) {
        if (!dev.connected) return -1;
        if (dev.batteryAvailable) return Math.round(dev.battery * 100);
        // Linux HID devices can report a battery through UPower alone.
        const prefix = "hid-" + dev.address.toLowerCase() + "-battery";
        for (const power of UPower.devices.values) {
            if (!power.ready || !power.nativePath.toLowerCase().split("/").pop().startsWith(prefix)) continue;
            if ((power.percentage > 0 && power.percentage <= 1) || power.state === UPowerDeviceState.Empty)
                return Math.round(power.percentage * 100);
        }
        return -1;
    }

    function isConnected(dev) {
        return dev.connected && !dev.pairing && dev.dbusPath !== pendingPath && dev !== failedLink;
    }

    // A failed profile connection can leave the pairing link up for a few seconds.
    Connections {
        target: popup.failedLink
        function onConnectedChanged() {
            if (!popup.failedLink?.connected) popup.failedLink = null;
        }
    }

    function toggleDevice(dev) {
        if (dev.pairing || dev.state === BluetoothDeviceState.Connecting
                || dev.state === BluetoothDeviceState.Disconnecting || dev.dbusPath === pendingPath) return;
        errorText = "";
        if (dev.connected && dev !== failedLink) {
            dev.disconnect();
        } else if (dev.paired && dev !== failedLink) {
            dev.connect();
        } else if (!pendingPath) {
            pendingPath = dev.dbusPath;
            if (dev === failedLink) failedLink = null;
            pendingStatus = dev.paired ? "Connecting..." : "Pairing...";
            pairProcess.exec(["/usr/bin/python3", Quickshell.shellPath("bluetooth-pair.py"), pendingPath]);
        }
    }

    // Pair creates a temporary link. Only count it once Connect has completed.
    Process {
        id: pairProcess
        stdout: SplitParser {
            onRead: line => {
                if (line === "connecting") popup.pendingStatus = "Connecting...";
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (this.text.trim()) console.warn("Bluetooth pairing", this.text.trim())
        }
        onExited: (code, status) => {
            if (code !== 0 || status !== 0) {
                const link = popup.sortedDevices.find(d => d.dbusPath === popup.pendingPath);
                if (link?.connected) popup.failedLink = link;
                popup.errorText = popup.pendingStatus === "Connecting..."
                    ? "Connection failed — retry"
                    : "Pairing failed — try Overskride";
                clearError.restart();
            }
            popup.pendingPath = "";
        }
    }

    Timer {
        id: clearError
        interval: 8000
        onTriggered: popup.errorText = ""
    }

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
            if (isConnected(a) !== isConnected(b)) return isConnected(a) ? -1 : 1;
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
            if (isConnected(sortedDevices[i])) c++;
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
        if (dev.dbusPath === pendingPath) return pendingStatus;
        if (dev === failedLink) return "Retry";
        if (dev.pairing) return "Pairing...";
        if (dev.state === BluetoothDeviceState.Connecting) return "Connecting...";
        if (dev.state === BluetoothDeviceState.Disconnecting) return "Disconnecting...";
        if (dev.connected) return "Connected";
        if (dev.paired) return "Paired";
        return "Pair";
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
                margins: 14
            }
            spacing: 12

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
                    Layout.preferredWidth: scanLabel.implicitWidth + 16
                    Layout.preferredHeight: 28
                    radius: Theme.radiusSm
                    color: popup.btScanning ? Theme.surfaceActive : (scanMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                    border.width: 1
                    border.color: popup.btScanning ? Theme.borderActive : Theme.border

                    Text {
                        id: scanLabel
                        anchors.centerIn: parent
                        text: popup.btScanning ? (popup.ownsScan ? "Stop Scan" : "Scanning...") : "Scan"
                        color: popup.btScanning ? Theme.text : Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                    }

                    MouseArea {
                        id: scanMouse
                        enabled: !popup.btScanning || popup.ownsScan
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (popup.btScanning) {
                                popup.stopScan();
                            } else if (popup.adapter) {
                                popup.ownsScan = true;
                                popup.adapter.discovering = true;
                            }
                        }
                    }
                }

                // Power toggle
                Rectangle {
                    Layout.preferredWidth: powerLabel.implicitWidth + 16
                    Layout.preferredHeight: 28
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
                implicitHeight: Math.min(360, contentHeight)
                clip: true
                spacing: 6
                model: popup.sortedDevices

                delegate: Rectangle {
                    id: deviceRow
                    required property var modelData
                    readonly property bool connected: popup.isConnected(modelData)
                    readonly property bool pending: popup.pendingPath === modelData.dbusPath
                    readonly property int battery: connected ? popup.batteryPercent(modelData) : -1
                    readonly property var rssi: popup.signalLevels[modelData.dbusPath]
                    readonly property bool canForget: modelData.paired && !modelData.connected && !pending
                    width: ListView.view.width
                    height: 42
                    radius: Theme.radiusSm
                    color: devMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.width: 1
                    border.color: connected ? Theme.ok : Theme.border

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 8
                        spacing: 8

                        Text {
                            text: popup.deviceGlyph(modelData.icon)
                            color: deviceRow.connected ? Theme.ok : Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 17
                        }

                        Text {
                            text: modelData.name || modelData.deviceName || modelData.address
                            textFormat: Text.PlainText
                            color: deviceRow.connected ? Theme.text : Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                            font.bold: deviceRow.connected
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            visible: deviceRow.battery >= 0
                            readonly property var icons: ["󰂎", "󰁺", "󰁻", "󰁼", "󰁽", "󰁾", "󰁿", "󰂀", "󰂁", "󰂂", "󰁹"]
                            text: visible ? `${icons[Math.round(deviceRow.battery / 10)]} ${deviceRow.battery}%` : ""
                            color: deviceRow.battery <= 15 ? Theme.danger : Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                        }

                        Text {
                            visible: deviceRow.rssi !== undefined
                            text: visible ? `${deviceRow.rssi} dBm` : ""
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                        }

                        Item {
                            Layout.preferredWidth: 18
                            Layout.preferredHeight: 16

                            Repeater {
                                model: [-90, -80, -70, -60]
                                Rectangle {
                                    required property int index
                                    required property int modelData
                                    x: index * 5
                                    anchors.bottom: parent.bottom
                                    width: 3
                                    height: 4 + index * 4
                                    radius: 1
                                    color: deviceRow.rssi >= modelData ? Theme.text : Theme.borderActive
                                }
                            }
                            Rectangle {
                                visible: deviceRow.rssi === undefined
                                anchors.centerIn: parent
                                width: 22
                                height: 2
                                rotation: 45
                                radius: 1
                                color: Theme.textMuted
                            }
                        }

                        Text {
                            text: popup.deviceStatus(modelData)
                            Layout.minimumWidth: deviceRow.canForget ? 42 : 72
                            horizontalAlignment: Text.AlignRight
                            color: deviceRow.connected ? Theme.ok : Theme.textDim
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                        }

                        // Forget button for paired disconnected devices
                        Rectangle {
                            visible: deviceRow.canForget
                            Layout.preferredWidth: 22
                            Layout.preferredHeight: 22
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
                        anchors.rightMargin: deviceRow.canForget ? 30 : 0
                        enabled: !deviceRow.pending && (!popup.pendingPath || modelData.paired || modelData.connected)
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: popup.toggleDevice(modelData)
                    }
                }
            }

            // Footer
            RowLayout {
                Layout.fillWidth: true
                Rectangle {
                    Layout.preferredWidth: btAppLabel.implicitWidth + 16
                    Layout.preferredHeight: 28
                    radius: Theme.radiusSm
                    color: btAppMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.width: 1
                    border.color: Theme.border
                    Text {
                        id: btAppLabel
                        anchors.centerIn: parent
                        text: "Overskride"
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                    }
                    MouseArea {
                        id: btAppMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            popup.open = false;
                            Quickshell.execDetached(["overskride"]);
                        }
                    }
                }
                Item { Layout.fillWidth: true }
                Text {
                    visible: popup.btEnabled
                    text: popup.errorText || (popup.btScanning
                        ? "Scanning..."
                        : (popup.connectedCount > 0 ? `${popup.connectedCount} connected` : "Ready"))
                    color: popup.errorText ? Theme.danger : Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSm
                }
            }
        }
    }
}
