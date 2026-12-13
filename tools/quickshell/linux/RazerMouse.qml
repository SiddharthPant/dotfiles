import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root
    visible: false

    property var reading: ({})
    readonly property bool available: !!reading.name
    readonly property string deviceName: reading.name || "Razer Mouse"
    readonly property int battery: reading.battery ?? -1
    readonly property bool charging: !!reading.charging
    readonly property int dpi: reading.dpi || 0
    readonly property int pollRate: reading.rate || 0
    readonly property var supportedPollRates: reading.rates || []
    readonly property var dpiStages: reading.stages || []

    function batteryColor(normal) {
        if (charging) return Theme.ok;
        if (battery <= 15) return Theme.danger;
        return battery <= 25 ? Theme.warn : normal;
    }

    function refresh() {
        if (mouseProc.running) mouseProc.write("refresh\n");
        else mouseProc.running = true;
    }

    function setDpi(value) {
        if (available) mouseProc.write("dpi " + Math.max(100, Math.min(35000, Math.round(value))) + "\n");
    }

    function setPollRate(rate) {
        if (available) mouseProc.write("rate " + Math.round(rate) + "\n");
    }

    Process {
        id: mouseProc
        command: ["/usr/bin/python3", Quickshell.shellPath("mouse.py")]
        stdinEnabled: true
        running: true
        onStarted: root.refresh()
        onExited: root.reading = ({})
        stdout: SplitParser {
            onRead: line => root.reading = JSON.parse(line)
        }
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        onTriggered: root.refresh()
    }
}
