//@ pragma UseQApplication
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Mpris

ShellRoot {
    id: root

    function closeAllPopups(except) {
        if (except !== networkPopup) networkPopup.open = false;
        if (except !== audioPopup) audioPopup.open = false;
        if (except !== bluetoothPopup) bluetoothPopup.open = false;
        if (except !== statsPopup) statsPopup.open = false;
        if (except !== powerPopup) powerPopup.open = false;
        if (except !== keepAwakePopup) keepAwakePopup.open = false;
        if (except !== mediaPopup) mediaPopup.open = false;
        if (except !== mousePopup) mousePopup.open = false;
        if (except !== windowPopup) windowPopup.open = false;
        if (except !== launcher) launcher.open = false;
        if (except !== keybinds) keybinds.open = false;
        if (except !== clipboard) clipboard.open = false;
        if (except !== notifications) notifications.open = false;
        if (except !== wallpaperPicker) wallpaperPicker.open = false;
        if (except !== trayMenuPopup) trayMenuPopup.open = false;
    }

    Connections {
        target: Hyprland
        function onRawEvent(event) {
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
        notificationCount: notifications.count
        notificationsDnd: notifications.dnd
        notificationsOpen: notifications.open
        statsOpen: statsPopup.open
        audioOpen: audioPopup.open
        bluetoothOpen: bluetoothPopup.open
        networkOpen: networkPopup.open
        powerOpen: powerPopup.open
        mediaOpen: mediaPopup.open
        mouseOpen: mousePopup.open
        windowOpen: windowPopup.open
        keepAwakeOpen: keepAwakePopup.open

        onClosePopups: root.closeAllPopups(null)
        onToggleMediaPopup: rightMargin => {
            root.closeAllPopups(mediaPopup);
            mediaPopup.anchorRightMargin = rightMargin;
            mediaPopup.open = !mediaPopup.open;
        }
        onToggleMousePopup: rightMargin => {
            root.closeAllPopups(mousePopup);
            mousePopup.anchorRightMargin = rightMargin;
            mousePopup.open = !mousePopup.open;
        }
        onToggleWindowPopup: leftMargin => {
            root.closeAllPopups(windowPopup);
            windowPopup.anchorLeftMargin = leftMargin;
            windowPopup.open = !windowPopup.open;
        }
        onToggleStatsPopup: rightMargin => {
            root.closeAllPopups(statsPopup);
            statsPopup.anchorRightMargin = rightMargin;
            statsPopup.open = !statsPopup.open;
        }
        onToggleAudioPopup: rightMargin => {
            root.closeAllPopups(audioPopup);
            audioPopup.anchorRightMargin = rightMargin;
            audioPopup.open = !audioPopup.open;
        }
        onToggleBluetoothPopup: rightMargin => {
            root.closeAllPopups(bluetoothPopup);
            bluetoothPopup.anchorRightMargin = rightMargin;
            bluetoothPopup.open = !bluetoothPopup.open;
        }
        onToggleNetworkPopup: rightMargin => {
            root.closeAllPopups(networkPopup);
            networkPopup.anchorRightMargin = rightMargin;
            networkPopup.open = !networkPopup.open;
        }
        onToggleKeepAwakePopup: rightMargin => {
            root.closeAllPopups(keepAwakePopup);
            keepAwakePopup.anchorRightMargin = rightMargin;
            keepAwakePopup.open = !keepAwakePopup.open;
        }
        onTogglePowerPopup: rightMargin => {
            root.closeAllPopups(powerPopup);
            powerPopup.anchorRightMargin = rightMargin;
            powerPopup.open = !powerPopup.open;
        }
        onToggleLauncher: {
            root.closeAllPopups(launcher);
            launcher.open = !launcher.open;
        }
        onToggleNotifications: {
            root.closeAllPopups(notifications);
            notifications.open = !notifications.open;
        }
        onToggleNotificationsDnd: {
            notifications.dnd = !notifications.dnd;
        }
        onOpenTrayMenu: (menuHandle, rightMargin) => {
            root.closeAllPopups(trayMenuPopup);
            trayMenuPopup.openFor(menuHandle, rightMargin);
        }
    }

    SysStatsPopup {
        id: statsPopup
        stats: bar.sysStats
    }

    MediaPopup {
        id: mediaPopup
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

    TrayMenuPopup {
        id: trayMenuPopup
    }

    Launcher {
        id: launcher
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
    }

    Notifications {
        id: notifications
    }
    Osd {}
    Polkit {}

    IpcHandler {
        target: "launcher"
        function toggle() {
            root.closeAllPopups(launcher);
            launcher.open = !launcher.open;
        }
    }

    IpcHandler {
        target: "keybinds"
        function toggle() {
            root.closeAllPopups(keybinds);
            keybinds.open = !keybinds.open;
        }
    }

    IpcHandler {
        target: "clipboard"
        function toggle() {
            root.closeAllPopups(clipboard);
            clipboard.open = !clipboard.open;
        }
    }

    IpcHandler {
        target: "network"
        function toggle() {
            root.closeAllPopups(networkPopup);
            networkPopup.open = !networkPopup.open;
        }
    }

    IpcHandler {
        target: "audio"
        function toggle() {
            root.closeAllPopups(audioPopup);
            audioPopup.open = !audioPopup.open;
        }
    }

    IpcHandler {
        target: "bluetooth"
        function toggle() {
            root.closeAllPopups(bluetoothPopup);
            bluetoothPopup.open = !bluetoothPopup.open;
        }
    }

    IpcHandler {
        target: "stats"
        function toggle() {
            root.closeAllPopups(statsPopup);
            statsPopup.open = !statsPopup.open;
        }
    }

    IpcHandler {
        target: "power"
        function toggle() {
            root.closeAllPopups(powerPopup);
            powerPopup.open = !powerPopup.open;
        }
    }

    IpcHandler {
        target: "keepawake"
        function toggle() {
            root.closeAllPopups(keepAwakePopup);
            keepAwakePopup.open = !keepAwakePopup.open;
        }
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
        function toggle() {
            root.closeAllPopups(mousePopup);
            mousePopup.open = !mousePopup.open;
        }
    }

    IpcHandler {
        target: "window"
        function toggle() {
            root.closeAllPopups(windowPopup);
            windowPopup.open = !windowPopup.open;
        }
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
        function toggle() {
            root.closeAllPopups(notifications);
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
            root.closeAllPopups(null);
            colorPicker.pick();
        }
    }

    IpcHandler {
        target: "wallpaper"
        function toggle() {
            root.closeAllPopups(wallpaperPicker);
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
            let fallback = null;
            for (let i = 0; i < list.length; i++) {
                if (list[i] && list[i].canControl) {
                    if (list[i].isPlaying) return list[i];
                    if (!fallback) fallback = list[i];
                }
            }
            return fallback;
        }
        function toggle() {
            root.closeAllPopups(mediaPopup);
            mediaPopup.open = !mediaPopup.open;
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
