//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

ShellRoot {
    id: root

    readonly property var popups: [
        networkPopup, audioPopup, bluetoothPopup, statsPopup, powerPopup, keepAwakePopup, mousePopup,
        windowPopup, launcher, keybinds, clipboard, notifications, wallpaperPicker
    ]

    function closeAllPopups(except) {
        for (const popup of popups) if (popup !== except) popup.open = false;
    }

    function togglePopup(popup, rightMargin) {
        closeAllPopups(popup);
        if (rightMargin !== undefined) popup.anchorRightMargin = rightMargin;
        popup.open = !popup.open;
    }

    function sessionAction(id) {
        closeAllPopups(powerPopup);
        powerPopup.request(id);
    }

    Timer {
        id: workspaceRefresh
        interval: 30
        onTriggered: {
            Hyprland.refreshWorkspaces();
            Hyprland.refreshMonitors();
            Hyprland.refreshToplevels();
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
            // A workspace swap produces three ID changes in one dispatch.
            if (event.name === "changeworkspaceid" || event.name === "pin") workspaceRefresh.restart();
            if (event.name !== "openwindow") return;
            const parts = event.data.split(",");
            const cls = (parts[2] || "").toLowerCase();
            const title = parts.slice(3).join(",");
            if ((cls === "flameshot" || cls === "org.flameshot.flameshot") && title === "flameshot") {
                root.closeAllPopups(null);
            }
        }
    }

    Wallpaper {
        id: wallpaper
    }

    Bar {
        id: bar
        activeMediaPlayer: audioPopup.activePlayer
        wiredDevice: networkPopup.wiredDevice
        wifiDevice: networkPopup.wifiDevice
        clipboardOpen: clipboard.open
        notificationCount: notifications.count
        notificationsDnd: notifications.dnd
        notificationsOpen: notifications.open
        statsOpen: statsPopup.open
        audioOpen: audioPopup.open
        bluetoothOpen: bluetoothPopup.open
        btConnectedCount: bluetoothPopup.connectedCount
        networkOpen: networkPopup.open
        powerOpen: powerPopup.open
        mouseOpen: mousePopup.open
        windowOpen: windowPopup.open
        keepAwakeOpen: keepAwakePopup.open

        onClosePopups: root.closeAllPopups(null)
        onToggleMediaPopup: margin => {
            audioPopup.scrollToMediaOnOpen = !audioPopup.open;
            root.togglePopup(audioPopup, margin);
        }
        onToggleWindowPopup: margin => {
            windowPopup.anchorLeftMargin = margin;
            root.togglePopup(windowPopup);
        }
        onToggleMousePopup: margin => root.togglePopup(mousePopup, margin)
        onToggleStatsPopup: margin => root.togglePopup(statsPopup, margin)
        onToggleAudioPopup: margin => root.togglePopup(audioPopup, margin)
        onToggleBluetoothPopup: margin => root.togglePopup(bluetoothPopup, margin)
        onToggleNetworkPopup: margin => root.togglePopup(networkPopup, margin)
        onToggleKeepAwakePopup: margin => root.togglePopup(keepAwakePopup, margin)
        onTogglePowerPopup: margin => root.togglePopup(powerPopup, margin)
        onToggleLauncher: root.togglePopup(launcher)
        onToggleClipboardPopup: margin => root.togglePopup(clipboard, margin)
        onToggleNotifications: root.togglePopup(notifications)
        onToggleNotificationsDnd: notifications.dnd = !notifications.dnd
    }

    SysStatsPopup {
        id: statsPopup
        stats: bar.sysStats
    }

    MousePopup {
        id: mousePopup
        mouse: bar.razerMouse
    }

    WindowPopup {
        id: windowPopup
    }

    AudioPopup {
        id: audioPopup
    }

    BluetoothPopup {
        id: bluetoothPopup
    }

    NetworkPopup {
        id: networkPopup
    }

    KeepAwakePopup {
        id: keepAwakePopup
        controller: bar.keepAwake
    }

    PowerPopup {
        id: powerPopup
        onOpenWallpaperPicker: {
            root.closeAllPopups(wallpaperPicker);
            wallpaperPicker.open = true;
        }
    }

    Launcher {
        id: launcher
        sessionActions: powerPopup.sessionActions
        onRequestSessionAction: id => root.sessionAction(id)
        onPickColor: colorPicker.pick()
        onOpenWallpaperPicker: {
            root.closeAllPopups(wallpaperPicker);
            wallpaperPicker.open = true;
        }
        onNextWallpaper: wallpaper.nextWallpaper()
        onPreviousWallpaper: wallpaper.previousWallpaper()
        onOpenKeybinds: {
            root.closeAllPopups(keybinds);
            keybinds.open = true;
        }
        onOpenKeepAwake: {
            root.closeAllPopups(keepAwakePopup);
            keepAwakePopup.anchorRightMargin = 46;
            keepAwakePopup.open = true;
        }
    }

    Keybinds {
        id: keybinds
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
        screen: bar.screen
    }

    Notifications {
        id: notifications
        mouse: bar.razerMouse
    }
    Osd {}
    Polkit {}

    IpcHandler {
        target: "launcher"
        function toggle() { root.togglePopup(launcher); }
    }

    IpcHandler {
        target: "keybinds"
        function toggle() { root.togglePopup(keybinds); }
    }

    IpcHandler {
        target: "clipboard"
        function toggle() { bar.toggleClipboard(); }
    }

    IpcHandler {
        target: "network"
        function toggle() { root.togglePopup(networkPopup); }
    }

    IpcHandler {
        target: "audio"
        function toggle() { root.togglePopup(audioPopup); }
    }

    IpcHandler {
        target: "bluetooth"
        function toggle() { root.togglePopup(bluetoothPopup); }
    }

    IpcHandler {
        target: "stats"
        function toggle() { root.togglePopup(statsPopup); }
    }

    IpcHandler {
        target: "power"
        function confirmLogout() { root.sessionAction("logout"); }
        function toggle() { root.togglePopup(powerPopup); }
    }

    IpcHandler {
        target: "keepawake"
        function toggle() { root.togglePopup(keepAwakePopup); }
        function on() {
            bar.keepAwake.enableIndefinite();
        }
        function off() {
            bar.keepAwake.disable();
        }
        function minutes(mins: int) {
            bar.keepAwake.enableForMinutes(mins);
        }
    }

    IpcHandler {
        target: "mouse"
        function toggle() { root.togglePopup(mousePopup); }
    }

    IpcHandler {
        target: "window"
        function toggle() { root.togglePopup(windowPopup); }
    }

    IpcHandler {
        target: "theme"
        function toggle() {
            Theme.toggleMode();
        }
        function dark() {
            Theme.setDark(true);
        }
        function light() {
            Theme.setDark(false);
        }
    }

    IpcHandler {
        target: "notifications"
        function toggle() { root.togglePopup(notifications); }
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
            root.closeAllPopups(null);
            colorPicker.pick();
        }
    }

    IpcHandler {
        target: "wallpaper"
        function toggle() { root.togglePopup(wallpaperPicker); }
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
        function toggle() {
            audioPopup.scrollToMediaOnOpen = !audioPopup.open;
            root.togglePopup(audioPopup);
        }
        function playPause() {
            const p = audioPopup.activePlayer;
            if (p) p.togglePlaying();
        }
        function next() {
            const p = audioPopup.activePlayer;
            if (p) p.next();
        }
        function previous() {
            const p = audioPopup.activePlayer;
            if (p) p.previous();
        }
    }
}
