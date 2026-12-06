import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Item {
    id: ctrl

    property var inhibitWindow: null
    property bool active: false
    property bool indefinite: false
    property int remainingSeconds: 0
    property int totalSeconds: 0

    readonly property string shortLabel: {
        if (!active) return "";
        if (indefinite) return "∞";
        const s = Math.max(0, remainingSeconds);
        const h = Math.floor(s / 3600);
        const m = Math.floor((s % 3600) / 60);
        const sec = s % 60;
        if (h > 0) return m > 0 ? `${h}h${m}m` : `${h}h`;
        if (m > 0) return `${m}m`;
        return `${sec}s`;
    }

    readonly property string fullLabel: {
        if (!active) return "Off";
        if (indefinite) return "∞ Active";
        const s = Math.max(0, remainingSeconds);
        const h = Math.floor(s / 3600);
        const m = Math.floor((s % 3600) / 60);
        const sec = s % 60;
        const pad = n => (n < 10 ? "0" : "") + n;
        if (h > 0) return `${h}:${pad(m)}:${pad(sec)} left`;
        return `${pad(m)}:${pad(sec)} left`;
    }

    function enableIndefinite() {
        indefinite = true;
        remainingSeconds = 0;
        totalSeconds = 0;
        active = true;
    }

    function enableForMinutes(mins) {
        const secs = Math.max(60, Math.round(mins * 60));
        indefinite = false;
        totalSeconds = secs;
        remainingSeconds = secs;
        active = true;
    }

    function extendMinutes(mins) {
        if (!active || indefinite) return;
        const add = Math.round(mins * 60);
        remainingSeconds += add;
        totalSeconds += add;
    }

    function disable() {
        active = false;
        indefinite = false;
        remainingSeconds = 0;
        totalSeconds = 0;
    }

    function toggleIndefinite() {
        if (active) disable();
        else enableIndefinite();
    }

    // 1. Native Wayland idle-inhibit protocol (pauses hypridle lock, DPMS & suspend)
    IdleInhibitor {
        window: ctrl.inhibitWindow
        enabled: ctrl.active && ctrl.inhibitWindow !== null
    }

    // 2. systemd-logind idle+sleep block inhibitor (shows up in `systemd-inhibit --list`)
    Process {
        id: logindInhibitProc
        running: ctrl.active
        command: [
            "systemd-inhibit",
            "--what=idle:sleep",
            "--who=Quickshell",
            "--why=Keep Awake active",
            "--mode=block",
            "sleep", "infinity"
        ]
    }

    // Countdown tick for timed sessions
    Timer {
        interval: 1000
        repeat: true
        running: ctrl.active && !ctrl.indefinite
        onTriggered: {
            if (ctrl.remainingSeconds > 1) {
                ctrl.remainingSeconds -= 1;
            } else {
                ctrl.disable();
                Quickshell.execDetached([
                    "notify-send",
                    "-a", "Keep Awake",
                    "-t", "3000",
                    "Keep Awake Ended",
                    "Normal idle, DPMS, and sleep timers resumed"
                ]);
            }
        }
    }
}
