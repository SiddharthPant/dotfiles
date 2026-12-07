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

    property string netIface: ""
    property real netRxBytesPerSec: 0
    property real netTxBytesPerSec: 0
    property string netRxText: "0.0 KB/s"
    property string netTxText: "0.0 KB/s"
    property bool netActive: false

    property real _prevTotal: 0
    property real _prevIdle: 0
    property string _prevNetIface: ""
    property real _prevNetRx: -1
    property real _prevNetTx: -1
    property real _prevNetMs: 0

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

    Process {
        id: netProc
        command: [
            "awk",
            "FILENAME == \"/proc/net/route\" { if (FNR > 1 && $2 == \"00000000\" && ($8 == \"00000000\" || $8 == \"00000080\")) { prio = ($8 == \"00000080\") ? 0 : 1; m = $7 + 0; if (best == \"\" || prio < best_p || (prio == best_p && m < best_m)) { best = $1; best_p = prio; best_m = m; } } next; } " +
            "FILENAME == \"/proc/net/ipv6_route\" { if (best == \"\" && $1 == \"00000000000000000000000000000000\" && $2 == \"00\" && $10 != \"lo\" && $6 != \"ffffffff\") { if (best6 == \"\" || $6 < best6_m) { best6 = $10; best6_m = $6; } } next; } " +
            "FNR > 2 { if (best == \"\") best = best6; if (best == \"\") exit; split($0, a, \":\"); gsub(/^[ \\t]+|[ \\t]+$/, \"\", a[1]); if (a[1] == best) { split(a[2], b); print a[1], b[1], b[9]; exit; } }",
            "/proc/net/route",
            "/proc/net/ipv6_route",
            "/proc/net/dev"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = this.text.trim();
                const now = Date.now();
                if (!raw) {
                    root.netActive = false;
                    root.netIface = "";
                    root.netRxBytesPerSec = 0;
                    root.netTxBytesPerSec = 0;
                    root.netRxText = root.formatNetRate(0);
                    root.netTxText = root.formatNetRate(0);
                    root._prevNetIface = "";
                    root._prevNetRx = -1;
                    root._prevNetTx = -1;
                    root._prevNetMs = 0;
                    return;
                }

                const parts = raw.split(/\s+/);
                if (parts.length < 3) return;
                const iface = parts[0];
                const rx = Number(parts[1]);
                const tx = Number(parts[2]);
                if (isNaN(rx) || isNaN(tx)) return;

                root.netActive = true;
                root.netIface = iface;

                const dt = root._prevNetMs > 0 ? (now - root._prevNetMs) / 1000.0 : 0;
                if (root._prevNetIface === iface && root._prevNetRx >= 0 && rx >= root._prevNetRx && tx >= root._prevNetTx && dt >= 0.2 && dt <= 10.0) {
                    const rxRate = (rx - root._prevNetRx) / dt;
                    const txRate = (tx - root._prevNetTx) / dt;
                    root.netRxBytesPerSec = rxRate;
                    root.netTxBytesPerSec = txRate;
                    root.netRxText = root.formatNetRate(rxRate);
                    root.netTxText = root.formatNetRate(txRate);
                } else {
                    root.netRxBytesPerSec = 0;
                    root.netTxBytesPerSec = 0;
                    root.netRxText = root.formatNetRate(0);
                    root.netTxText = root.formatNetRate(0);
                }

                root._prevNetIface = iface;
                root._prevNetRx = rx;
                root._prevNetTx = tx;
                root._prevNetMs = now;
            }
        }
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!netProc.running) {
                netProc.running = true;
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
