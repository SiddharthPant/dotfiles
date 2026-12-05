import QtQuick
import Quickshell.Io

Item {
    id: root
    visible: false

    property int cpuPercent: 0
    property int memPercent: 0
    property int gpuPercent: 0
    property int gpuTemp: 0
    property bool hasGpu: false

    property real _prevTotal: 0
    property real _prevIdle: 0

    Process {
        id: statsProc
        command: [
            "sh", "-c",
            "head -n 1 /proc/stat; grep -E '^(MemTotal|MemAvailable):' /proc/meminfo; nvidia-smi --query-gpu=utilization.gpu,temperature.gpu --format=csv,noheader,nounits 2>/dev/null || true"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n");
                let memTotal = 0;
                let memAvail = 0;

                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i].trim();
                    if (line.startsWith("cpu ")) {
                        const parts = line.split(/\s+/).slice(1).map(Number);
                        if (parts.length >= 4) {
                            const idle = parts[3] + (parts[4] || 0);
                            let total = 0;
                            for (let j = 0; j < parts.length; j++) total += parts[j];
                            if (root._prevTotal > 0 && total > root._prevTotal) {
                                const dt = total - root._prevTotal;
                                const di = idle - root._prevIdle;
                                root.cpuPercent = Math.max(0, Math.min(100, Math.round(100 * (dt - di) / dt)));
                            }
                            root._prevTotal = total;
                            root._prevIdle = idle;
                        }
                    } else if (line.startsWith("MemTotal:")) {
                        memTotal = Number(line.split(/\s+/)[1]) || 0;
                    } else if (line.startsWith("MemAvailable:")) {
                        memAvail = Number(line.split(/\s+/)[1]) || 0;
                    } else if (line.indexOf(",") !== -1) {
                        const gpuParts = line.split(",");
                        const util = parseInt(gpuParts[0], 10);
                        const temp = parseInt(gpuParts[1], 10);
                        if (!isNaN(util) && !isNaN(temp)) {
                            root.gpuPercent = util;
                            root.gpuTemp = temp;
                            root.hasGpu = true;
                        }
                    }
                }

                if (memTotal > 0) {
                    root.memPercent = Math.max(0, Math.min(100, Math.round(100 * (memTotal - memAvail) / memTotal)));
                }
            }
        }
    }

    Timer {
        interval: 3000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!statsProc.running) {
                statsProc.running = true;
            }
        }
    }
}
