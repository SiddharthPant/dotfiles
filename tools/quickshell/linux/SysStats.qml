import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root
    visible: false

    property bool detailed: false
    onDetailedChanged: if (detailed && sampler.running) {
        sampler.sample();
        tick.restart();
    }
    property var snapshot: ({})
    readonly property int cpuPercent: snapshot.cpu || 0
    readonly property int memPercent: snapshot.mem || 0
    readonly property string netIface: snapshot.iface || ""
    readonly property bool netActive: netIface.length > 0
    readonly property real netRxBytesPerSec: snapshot.rx || 0
    readonly property real netTxBytesPerSec: snapshot.tx || 0
    readonly property string netRxText: formatNetRate(netRxBytesPerSec)
    readonly property string netTxText: formatNetRate(netTxBytesPerSec)

    property var gpu: []
    readonly property bool hasGpu: gpu.length === 5
    readonly property int gpuPercent: gpu[0] || 0
    readonly property int gpuTemp: gpu[1] || 0

    function formatNetRate(bytesPerSec) {
        if (!bytesPerSec || bytesPerSec <= 0) return "0.0 KB/s";
        const kb = bytesPerSec / 1024;
        if (kb < 10) return kb.toFixed(1) + " KB/s";
        if (kb < 1000) return Math.round(kb) + " KB/s";
        const mb = kb / 1024;
        if (mb < 100) return mb.toFixed(1) + " MB/s";
        if (mb < 1024) return Math.round(mb) + " MB/s";
        return (mb / 1024).toFixed(2) + " GB/s";
    }

    Process {
        id: sampler
        command: ["/usr/bin/python3", Quickshell.shellPath("stats.py")]
        stdinEnabled: true
        running: true
        function sample() { write(root.detailed ? "details\n" : "summary\n"); }
        onStarted: sample()
        stdout: SplitParser {
            onRead: line => root.snapshot = JSON.parse(line)
        }
    }

    Timer {
        id: tick
        interval: 1000
        running: true
        repeat: true
        onTriggered: {
            if (sampler.running) sampler.sample();
            else sampler.running = true;
        }
    }

    // A single GPU stream serves the bar and the details window.
    Process {
        id: nvidia
        command: ["stdbuf", "-oL", "nvidia-smi", "--id=0", "--loop=3",
                  "--query-gpu=utilization.gpu,temperature.gpu,memory.used,memory.total,power.draw",
                  "--format=csv,noheader,nounits"]
        running: true
        onStarted: gpuTimeout.restart()
        onExited: {
            root.gpu = [];
            gpuTimeout.stop();
        }
        stdout: SplitParser {
            onRead: line => {
                const values = line.split(",").map(Number);
                if (values.length === 5 && Number.isFinite(values[0]) && Number.isFinite(values[1])) {
                    root.gpu = values;
                    gpuTimeout.restart();
                }
            }
        }
    }

    Timer {
        id: gpuTimeout
        interval: 12000
        onTriggered: {
            root.gpu = [];
            nvidia.running = false;
        }
    }

    Timer {
        interval: 60000
        running: !nvidia.running
        onTriggered: nvidia.running = true
    }
}
