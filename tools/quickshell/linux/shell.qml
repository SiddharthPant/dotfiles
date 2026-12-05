//@ pragma UseQApplication
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

ShellRoot {
    Bar {
        id: bar
        onToggleNetworkPopup: {
            launcher.open = false;
            clipboard.open = false;
            networkPopup.open = !networkPopup.open;
        }
        onToggleLauncher: {
            networkPopup.open = false;
            clipboard.open = false;
            launcher.open = !launcher.open;
        }
    }

    NetworkPopup {
        id: networkPopup
    }

    Launcher {
        id: launcher
        onPickColor: colorPicker.pick()
    }

    ColorPicker {
        id: colorPicker
    }

    Clipboard {
        id: clipboard
    }

    Notifications {}
    Osd {}
    Polkit {}

    IpcHandler {
        target: "launcher"
        function toggle() {
            networkPopup.open = false;
            clipboard.open = false;
            launcher.open = !launcher.open;
        }
    }

    IpcHandler {
        target: "clipboard"
        function toggle() {
            networkPopup.open = false;
            launcher.open = false;
            clipboard.open = !clipboard.open;
        }
    }

    IpcHandler {
        target: "network"
        function toggle() {
            launcher.open = false;
            clipboard.open = false;
            networkPopup.open = !networkPopup.open;
        }
    }

    IpcHandler {
        target: "colorpicker"
        function pick() {
            networkPopup.open = false;
            clipboard.open = false;
            launcher.open = false;
            colorPicker.pick();
        }
    }

    IpcHandler {
        target: "media"
        function _activePlayer() {
            const list = Mpris.players ? Mpris.players.values : [];
            for (let i = 0; i < list.length; i++) {
                if (list[i] && list[i].canControl) return list[i];
            }
            return null;
        }
        function playPause() {
            const p = _activePlayer();
            if (p) p.togglePlaying();
        }
        function next() {
            const p = _activePlayer();
            if (p) p.next();
        }
        function previous() {
            const p = _activePlayer();
            if (p) p.previous();
        }
    }
}
