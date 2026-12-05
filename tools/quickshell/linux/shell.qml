//@ pragma UseQApplication
import Quickshell
import Quickshell.Io
import Quickshell.Services.Mpris

ShellRoot {
    Wallpaper {
        id: wallpaper
    }

    Bar {
        id: bar
        notificationCount: notifications.count
        notificationsDnd: notifications.dnd
        notificationsOpen: notifications.open
        onToggleNetworkPopup: {
            launcher.open = false;
            clipboard.open = false;
            notifications.open = false;
            wallpaperPicker.open = false;
            networkPopup.open = !networkPopup.open;
        }
        onToggleLauncher: {
            networkPopup.open = false;
            clipboard.open = false;
            notifications.open = false;
            wallpaperPicker.open = false;
            launcher.open = !launcher.open;
        }
        onToggleNotifications: {
            networkPopup.open = false;
            clipboard.open = false;
            launcher.open = false;
            wallpaperPicker.open = false;
            notifications.open = !notifications.open;
        }
        onToggleNotificationsDnd: {
            notifications.dnd = !notifications.dnd;
        }
    }

    NetworkPopup {
        id: networkPopup
    }

    Launcher {
        id: launcher
        onPickColor: colorPicker.pick()
        onOpenWallpaperPicker: {
            networkPopup.open = false;
            clipboard.open = false;
            notifications.open = false;
            wallpaperPicker.open = true;
        }
        onNextWallpaper: wallpaper.nextWallpaper()
        onPreviousWallpaper: wallpaper.previousWallpaper()
    }

    WallpaperPicker {
        id: wallpaperPicker
        wallpaper: wallpaper
    }

    ColorPicker {
        id: colorPicker
    }

    Clipboard {
        id: clipboard
    }

    Notifications {
        id: notifications
    }
    Osd {}
    Polkit {}

    IpcHandler {
        target: "launcher"
        function toggle() {
            networkPopup.open = false;
            clipboard.open = false;
            notifications.open = false;
            wallpaperPicker.open = false;
            launcher.open = !launcher.open;
        }
    }

    IpcHandler {
        target: "clipboard"
        function toggle() {
            networkPopup.open = false;
            launcher.open = false;
            notifications.open = false;
            wallpaperPicker.open = false;
            clipboard.open = !clipboard.open;
        }
    }

    IpcHandler {
        target: "network"
        function toggle() {
            launcher.open = false;
            clipboard.open = false;
            notifications.open = false;
            wallpaperPicker.open = false;
            networkPopup.open = !networkPopup.open;
        }
    }

    IpcHandler {
        target: "notifications"
        function toggle() {
            launcher.open = false;
            clipboard.open = false;
            networkPopup.open = false;
            wallpaperPicker.open = false;
            notifications.open = !notifications.open;
        }
        function toggleDnd() {
            notifications.dnd = !notifications.dnd;
        }
        function clear() {
            notifications.clearAll();
        }
    }

    IpcHandler {
        target: "colorpicker"
        function pick() {
            networkPopup.open = false;
            clipboard.open = false;
            launcher.open = false;
            notifications.open = false;
            wallpaperPicker.open = false;
            colorPicker.pick();
        }
    }

    IpcHandler {
        target: "wallpaper"
        function toggle() {
            networkPopup.open = false;
            clipboard.open = false;
            launcher.open = false;
            notifications.open = false;
            wallpaperPicker.open = !wallpaperPicker.open;
        }
        function set(path: string) {
            wallpaper.setWallpaper(path);
        }
        function next() {
            wallpaper.nextWallpaper();
        }
        function previous() {
            wallpaper.previousWallpaper();
        }
        function random() {
            wallpaper.randomWallpaper();
        }
        function clear() {
            wallpaper.clearWallpaper();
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
