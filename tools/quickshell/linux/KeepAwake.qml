import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: ctrl
    reloadableId: "keepAwake"

    property var inhibitWindow: null
    PersistentProperties {
        id: session
        reloadableId: "keepAwakeSession"
        property double until: 0
        property int duration: 0
    }

    property double now: Date.now()
    readonly property bool indefinite: session.until < 0
    readonly property bool active: indefinite || remainingSeconds > 0
    readonly property int remainingSeconds: Math.max(0, Math.ceil((session.until - now) / 1000))
    readonly property int totalSeconds: session.duration

    readonly property string shortLabel: {
        if (!active) return "";
        if (indefinite) return "∞";
        const s = remainingSeconds;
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
        const s = remainingSeconds;
        const h = Math.floor(s / 3600);
        const m = Math.floor((s % 3600) / 60);
        const sec = s % 60;
        const pad = n => (n < 10 ? "0" : "") + n;
        if (h > 0) return `${h}:${pad(m)}:${pad(sec)} left`;
        return `${pad(m)}:${pad(sec)} left`;
    }

    function enableIndefinite() {
        session.until = -1;
        session.duration = 0;
    }

    function enableForMinutes(mins) {
        now = Date.now();
        session.duration = Math.max(60, Math.round(mins * 60));
        session.until = now + session.duration * 1000;
    }

    function extendMinutes(mins) {
        if (!active || indefinite) return;
        const add = Math.round(mins * 60);
        session.until += add * 1000;
        session.duration += add;
    }

    function disable() {
        session.until = 0;
        session.duration = 0;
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
        running: ctrl.active
        onExited: (code, status) => {
            // Reloading the shell terminates the old inhibitor with SIGTERM.
            if (ctrl.active && !(status && code === 15))
                console.warn("Keep Awake sleep inhibitor exited", code, status);
        }
        command: [
            "systemd-inhibit",
            "--what=idle:sleep",
            "--who=Quickshell",
            "--why=Keep Awake active",
            "--mode=block",
            "sleep", "infinity"
        ]
    }

    Timer {
        interval: 1000
        repeat: true
        running: session.until > 0
        onTriggered: {
            ctrl.now = Date.now();
            if (ctrl.remainingSeconds > 0) return;
            ctrl.disable();
            Quickshell.execDetached(["notify-send", "-a", "Keep Awake", "-t", "3000",
                "Keep Awake Ended", "Normal idle, DPMS, and sleep timers resumed"]);
        }
    }
}
