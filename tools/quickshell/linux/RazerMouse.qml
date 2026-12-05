import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root
    visible: false

    property bool available: false
    property string serial: ""
    property string deviceName: "Razer Mouse"
    property int battery: -1
    property bool charging: false
    property int dpi: 0
    property int pollRate: 0
    property var supportedPollRates: []
    property var dpiStages: []

    function refresh() {
        if (!pollProc.running) pollProc.running = true;
    }

    function setDpi(value) {
        if (!serial || serial.length === 0) return;
        const v = Math.max(100, Math.min(35000, Math.round(value)));
        root.dpi = v;
        Quickshell.execDetached([
            "busctl", "--user", "call",
            "org.razer", "/org/razer/device/" + serial,
            "razer.device.dpi", "setDPI", "qq", String(v), String(v)
        ]);
        refreshAfterSet.restart();
    }

    function setPollRate(rate) {
        if (!serial || serial.length === 0) return;
        const r = Math.round(rate);
        root.pollRate = r;
        Quickshell.execDetached([
            "busctl", "--user", "call",
            "org.razer", "/org/razer/device/" + serial,
            "razer.device.misc", "setPollRate", "q", String(r)
        ]);
        refreshAfterSet.restart();
    }

    Timer {
        id: refreshAfterSet
        interval: 350
        repeat: false
        onTriggered: root.refresh()
    }

    Process {
        id: pollProc
        command: [
            "python3", "-c",
            "import json, subprocess, sys\n" +
            "def call(path, iface, method):\n" +
            "  out = subprocess.check_output(['busctl', '--user', '--json=short', 'call', 'org.razer', path, iface, method], text=True, stderr=subprocess.DEVNULL)\n" +
            "  return json.loads(out)['data']\n" +
            "try:\n" +
            "  devs = call('/org/razer', 'razer.devices', 'getDevices')[0]\n" +
            "except Exception:\n" +
            "  print('NONE'); sys.exit(0)\n" +
            "for s in devs:\n" +
            "  p = f'/org/razer/device/{s}'\n" +
            "  try:\n" +
            "    dtype = call(p, 'razer.device.misc', 'getDeviceType')[0]\n" +
            "  except Exception:\n" +
            "    continue\n" +
            "  if dtype != 'mouse': continue\n" +
            "  name = call(p, 'razer.device.misc', 'getDeviceName')[0]\n" +
            "  bat = -1; chg = False; dpi = 0; rate = 0; rates = []; stages = []\n" +
            "  try: bat = int(round(float(call(p, 'razer.device.power', 'getBattery')[0])))\n" +
            "  except Exception: pass\n" +
            "  try: chg = bool(call(p, 'razer.device.power', 'isCharging')[0])\n" +
            "  except Exception: pass\n" +
            "  try:\n" +
            "    d = call(p, 'razer.device.dpi', 'getDPI')[0]\n" +
            "    if d: dpi = int(d[0])\n" +
            "  except Exception: pass\n" +
            "  try: rate = int(call(p, 'razer.device.misc', 'getPollRate')[0])\n" +
            "  except Exception: pass\n" +
            "  try: rates = [int(x) for x in call(p, 'razer.device.misc', 'getSupportedPollRates')[0]]\n" +
            "  except Exception: pass\n" +
            "  try:\n" +
            "    st = call(p, 'razer.device.dpi', 'getDPIStages')[0]\n" +
            "    if len(st) >= 2: stages = [int(pair[0]) for pair in st[1]]\n" +
            "  except Exception: pass\n" +
            "  print(json.dumps({'serial': s, 'name': name, 'battery': bat, 'charging': chg, 'dpi': dpi, 'pollRate': rate, 'rates': rates, 'stages': stages}))\n" +
            "  sys.exit(0)\n" +
            "print('NONE')\n"
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = this.text.trim();
                if (!raw || raw === "NONE") {
                    root.available = false;
                    root.serial = "";
                    return;
                }
                try {
                    const data = JSON.parse(raw);
                    root.available = true;
                    root.serial = data.serial || "";
                    root.deviceName = data.name || "Razer Mouse";
                    // Keep last known battery if wireless mouse reports 0 while asleep
                    if (data.battery > 0 || root.battery < 0) {
                        root.battery = data.battery;
                    }
                    root.charging = !!data.charging;
                    if (data.dpi > 0) root.dpi = data.dpi;
                    if (data.pollRate > 0) root.pollRate = data.pollRate;
                    if (data.rates && data.rates.length > 0) root.supportedPollRates = data.rates;
                    if (data.stages) root.dpiStages = data.stages;
                } catch (e) {
                    root.available = false;
                }
            }
        }
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
