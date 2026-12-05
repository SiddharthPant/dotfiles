import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: popup

    property bool open: false
    property int anchorRightMargin: 10
    property var stats: null

    property string uptimeText: ""
    property string loadText: ""
    property string cpuTempText: ""
    property string memDetailText: ""
    property string swapDetailText: ""
    property int swapPercent: 0
    property string vramDetailText: ""
    property int vramPercent: 0
    property string gpuPowerText: ""
    property var topProcesses: []
    property real _prevCpuTotal: 0
    property var _prevProcTicks: ({})

    visible: open

    anchors {
        top: true
        right: true
    }

    margins {
        top: Theme.barHeight + 6
        right: Math.max(10, anchorRightMargin)
    }

    implicitWidth: 340
    implicitHeight: Math.min(500, contentCol.implicitHeight + 24)
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-stats"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore

    HyprlandFocusGrab {
        active: popup.open
        windows: [popup]
        onCleared: popup.open = false
    }

    Process {
        id: detailProc
        command: [
            "python3", "-c",
            "import glob, os, subprocess\n" +
            "with open('/proc/uptime') as f:\n" +
            "  sec = int(float(f.read().split()[0]))\n" +
            "  d, r = divmod(sec, 86400); h, r = divmod(r, 3600); m = r // 60\n" +
            "  up = (f'{d}d ' if d else '') + (f'{h}h ' if h or d else '') + f'{m}m'\n" +
            "with open('/proc/loadavg') as f:\n" +
            "  la = ' '.join(f.read().split()[:3])\n" +
            "mi = {}\n" +
            "with open('/proc/meminfo') as f:\n" +
            "  for line in f:\n" +
            "    k, v = line.split(':', 1)\n" +
            "    mi[k] = int(v.strip().split()[0])\n" +
            "mt = mi.get('MemTotal', 1); ma = mi.get('MemAvailable', 0)\n" +
            "mu = max(0, mt - ma)\n" +
            "st = mi.get('SwapTotal', 0); sf = mi.get('SwapFree', 0)\n" +
            "su = max(0, st - sf)\n" +
            "sp = int(round(100 * su / st)) if st > 0 else 0\n" +
            "ct = ''\n" +
            "for p in glob.glob('/sys/class/hwmon/hwmon*/name'):\n" +
            "  if open(p).read().strip() == 'k10temp':\n" +
            "    t = os.path.join(os.path.dirname(p), 'temp1_input')\n" +
            "    if os.path.exists(t):\n" +
            "      ct = f'{int(open(t).read().strip()) // 1000}°C'\n" +
            "      break\n" +
            "print(f'UP\\t{up}')\n" +
            "print(f'LOAD\\t{la}')\n" +
            "print(f'CPUTEMP\\t{ct}')\n" +
            "print(f'MEM\\t{mu/1048576:.1f} / {mt/1048576:.1f} GiB')\n" +
            "print(f'SWAP\\t{su/1048576:.1f} / {st/1048576:.1f} GiB\\t{sp}')\n" +
            "try:\n" +
            "  out = subprocess.check_output(['nvidia-smi', '--query-gpu=memory.used,memory.total,power.draw', '--format=csv,noheader,nounits'], text=True).strip()\n" +
            "  parts = [x.strip() for x in out.split(',')]\n" +
            "  vu, vt = float(parts[0]), float(parts[1])\n" +
            "  vp = int(round(100 * vu / vt)) if vt > 0 else 0\n" +
            "  pw = f'{int(round(float(parts[2])))}W' if len(parts) > 2 else ''\n" +
            "  print(f'GPU\\t{vu/1024:.1f} / {vt/1024:.1f} GiB\\t{vp}\\t{pw}')\n" +
            "except Exception:\n" +
            "  pass\n" +
            "try:\n" +
            "  with open('/proc/stat') as f:\n" +
            "    ctot = sum(int(x) for x in f.readline().split()[1:])\n" +
            "  print(f'CPUTOT\\t{ctot}')\n" +
            "  mypid = os.getpid()\n" +
            "  page_kb = os.sysconf('SC_PAGE_SIZE') // 1024\n" +
            "  for entry in os.scandir('/proc'):\n" +
            "    if not entry.name.isdigit(): continue\n" +
            "    pid = int(entry.name)\n" +
            "    if pid == mypid: continue\n" +
            "    try:\n" +
            "      with open(f'/proc/{pid}/stat') as f: s = f.read()\n" +
            "      l = s.find('('); r = s.rfind(')')\n" +
            "      if l == -1 or r == -1: continue\n" +
            "      comm = s[l+1:r]\n" +
            "      fields = s[r+2:].split()\n" +
            "      ticks = int(fields[11]) + int(fields[12])\n" +
            "      rss = int(fields[21])\n" +
            "      if ticks == 0 and rss == 0: continue\n" +
            "      mem = 100.0 * (rss * page_kb) / max(1, mt)\n" +
            "      print(f'PTICK\\t{pid}\\t{comm}\\t{ticks}\\t{mem:.1f}')\n" +
            "    except OSError:\n" +
            "      pass\n" +
            "except Exception:\n" +
            "  pass\n"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n");
                let cpuTot = 0;
                const snap = [];
                for (let i = 0; i < lines.length; i++) {
                    const parts = lines[i].split("\t");
                    if (parts[0] === "UP") popup.uptimeText = parts[1] || "";
                    else if (parts[0] === "LOAD") popup.loadText = parts[1] || "";
                    else if (parts[0] === "CPUTEMP") popup.cpuTempText = parts[1] || "";
                    else if (parts[0] === "MEM") popup.memDetailText = parts[1] || "";
                    else if (parts[0] === "SWAP") {
                        popup.swapDetailText = parts[1] || "";
                        popup.swapPercent = parseInt(parts[2], 10) || 0;
                    } else if (parts[0] === "GPU") {
                        popup.vramDetailText = parts[1] || "";
                        popup.vramPercent = parseInt(parts[2], 10) || 0;
                        popup.gpuPowerText = parts[3] || "";
                    } else if (parts[0] === "CPUTOT") {
                        cpuTot = Number(parts[1]) || 0;
                    } else if (parts[0] === "PTICK") {
                        snap.push({
                            pid: parts[1],
                            name: parts[2] || "",
                            ticks: Number(parts[3]) || 0,
                            memNum: Number(parts[4]) || 0,
                            mem: (parts[4] || "0.0") + "%"
                        });
                    }
                }

                const nextTicks = {};
                for (let i = 0; i < snap.length; i++) {
                    nextTicks[snap[i].pid] = snap[i].ticks;
                }

                if (popup._prevCpuTotal > 0 && cpuTot > popup._prevCpuTotal) {
                    const dt = cpuTot - popup._prevCpuTotal;
                    const ranked = [];
                    for (let i = 0; i < snap.length; i++) {
                        const item = snap[i];
                        const prev = popup._prevProcTicks[item.pid];
                        const delta = (prev !== undefined) ? Math.max(0, item.ticks - prev) : 0;
                        const cpuPct = Math.min(100, (100.0 * delta) / dt);
                        ranked.push({
                            name: item.name,
                            cpuNum: cpuPct,
                            cpu: cpuPct.toFixed(1) + "%",
                            memNum: item.memNum,
                            mem: item.mem
                        });
                    }
                    ranked.sort((a, b) => {
                        if (Math.abs(b.cpuNum - a.cpuNum) > 0.05) return b.cpuNum - a.cpuNum;
                        return b.memNum - a.memNum;
                    });
                    popup.topProcesses = ranked.slice(0, 5);
                } else if (popup.topProcesses.length === 0 && snap.length > 0) {
                    // Initial snapshot before first delta: show top memory holders briefly until 350ms delta completes
                    snap.sort((a, b) => b.memNum - a.memNum);
                    popup.topProcesses = snap.slice(0, 5).map(item => ({
                        name: item.name,
                        cpu: "—",
                        mem: item.mem
                    }));
                    firstDeltaTimer.restart();
                }

                if (cpuTot > 0) {
                    popup._prevCpuTotal = cpuTot;
                    popup._prevProcTicks = nextTicks;
                }
            }
        }
    }

    Timer {
        id: firstDeltaTimer
        interval: 350
        repeat: false
        onTriggered: {
            if (popup.open && !detailProc.running) detailProc.running = true;
        }
    }

    onOpenChanged: {
        if (!open) {
            firstDeltaTimer.stop();
            popup._prevCpuTotal = 0;
            popup._prevProcTicks = ({});
        }
    }

    Timer {
        interval: 2000
        running: popup.open
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!detailProc.running) detailProc.running = true;
        }
    }

    component MetricRow: ColumnLayout {
        property string label: ""
        property string valueText: ""
        property int percent: 0
        property color barColor: percent >= 85 ? Theme.danger : (percent >= 65 ? Theme.warn : Theme.accent)

        Layout.fillWidth: true
        spacing: 4

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: label
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSm
            }
            Item { Layout.fillWidth: true }
            Text {
                text: valueText
                color: Theme.text
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSm
            }
        }

        Rectangle {
            Layout.fillWidth: true
            height: 4
            radius: 2
            color: Theme.border
            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: parent.width * Math.max(0, Math.min(1, percent / 100))
                radius: 2
                color: barColor
            }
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
                Text {
                    text: "SYSTEM"
                    color: Theme.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    font.bold: true
                }
                Item { Layout.fillWidth: true }
                Text {
                    visible: popup.uptimeText.length > 0
                    text: `up ${popup.uptimeText}`
                    color: Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSm
                }
            }

            // Metrics card
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: metricsCol.implicitHeight + 16
                radius: Theme.radiusSm
                color: Theme.surface
                border.width: 1
                border.color: Theme.border

                ColumnLayout {
                    id: metricsCol
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        margins: 8
                    }
                    spacing: 8

                    MetricRow {
                        label: popup.cpuTempText.length > 0 ? `CPU (${popup.cpuTempText})` : "CPU"
                        percent: popup.stats ? popup.stats.cpuPercent : 0
                        valueText: `${popup.stats ? popup.stats.cpuPercent : 0}%`
                    }

                    MetricRow {
                        label: "Memory"
                        percent: popup.stats ? popup.stats.memPercent : 0
                        valueText: popup.memDetailText.length > 0
                            ? `${popup.memDetailText} (${popup.stats ? popup.stats.memPercent : 0}%)`
                            : `${popup.stats ? popup.stats.memPercent : 0}%`
                    }

                    MetricRow {
                        visible: popup.swapDetailText.length > 0
                        label: "Swap"
                        percent: popup.swapPercent
                        valueText: `${popup.swapDetailText} (${popup.swapPercent}%)`
                    }

                    MetricRow {
                        visible: popup.stats && popup.stats.hasGpu
                        label: popup.gpuPowerText.length > 0
                            ? `GPU (${popup.stats ? popup.stats.gpuTemp : 0}°C · ${popup.gpuPowerText})`
                            : `GPU (${popup.stats ? popup.stats.gpuTemp : 0}°C)`
                        percent: popup.stats ? popup.stats.gpuPercent : 0
                        valueText: `${popup.stats ? popup.stats.gpuPercent : 0}%`
                    }

                    MetricRow {
                        visible: popup.stats && popup.stats.hasGpu && popup.vramDetailText.length > 0
                        label: "VRAM"
                        percent: popup.vramPercent
                        valueText: `${popup.vramDetailText} (${popup.vramPercent}%)`
                    }
                }
            }

            // Top processes
            ColumnLayout {
                Layout.fillWidth: true
                visible: popup.topProcesses.length > 0
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "TOP PROCESSES"
                        color: Theme.textDim
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                        font.bold: true
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        visible: popup.loadText.length > 0
                        text: `load ${popup.loadText}`
                        color: Theme.textDim
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: procCol.implicitHeight + 12
                    radius: Theme.radiusSm
                    color: Theme.surface
                    border.width: 1
                    border.color: Theme.border

                    ColumnLayout {
                        id: procCol
                        anchors {
                            top: parent.top
                            left: parent.left
                            right: parent.right
                            margins: 6
                        }
                        spacing: 3

                        // Column headers
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Text {
                                text: "PROCESS"
                                color: Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.bold: true
                                Layout.fillWidth: true
                            }
                            Text {
                                text: "CPU"
                                color: Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.bold: true
                                Layout.preferredWidth: 46
                                horizontalAlignment: Text.AlignRight
                            }
                            Text {
                                text: "MEM"
                                color: Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                font.bold: true
                                Layout.preferredWidth: 42
                                horizontalAlignment: Text.AlignRight
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Theme.border
                        }

                        Repeater {
                            model: popup.topProcesses
                            RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 8
                                Text {
                                    text: modelData.name
                                    color: Theme.text
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSm
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Text {
                                    text: modelData.cpu
                                    color: Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSm
                                    Layout.preferredWidth: 46
                                    horizontalAlignment: Text.AlignRight
                                }
                                Text {
                                    text: modelData.mem
                                    color: Theme.textDim
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSm
                                    Layout.preferredWidth: 42
                                    horizontalAlignment: Text.AlignRight
                                }
                            }
                        }
                    }
                }
            }

            // Footer (Advanced TUI buttons)
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    Layout.preferredWidth: btopLabel.implicitWidth + 14
                    Layout.preferredHeight: 24
                    radius: Theme.radiusSm
                    color: btopMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.width: 1
                    border.color: Theme.border
                    Text {
                        id: btopLabel
                        anchors.centerIn: parent
                        text: "btop"
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                    }
                    MouseArea {
                        id: btopMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            popup.open = false;
                            Quickshell.execDetached(["ghostty", "--class=com.pinaka.tui", "-e", "btop"]);
                        }
                    }
                }

                Rectangle {
                    visible: popup.stats && popup.stats.hasGpu
                    Layout.preferredWidth: nvtopLabel.implicitWidth + 14
                    Layout.preferredHeight: 24
                    radius: Theme.radiusSm
                    color: nvtopMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.width: 1
                    border.color: Theme.border
                    Text {
                        id: nvtopLabel
                        anchors.centerIn: parent
                        text: "nvtop"
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                    }
                    MouseArea {
                        id: nvtopMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            popup.open = false;
                            Quickshell.execDetached(["ghostty", "--class=com.pinaka.tui", "-e", "nvtop"]);
                        }
                    }
                }

                Item { Layout.fillWidth: true }
            }
        }
    }
}
