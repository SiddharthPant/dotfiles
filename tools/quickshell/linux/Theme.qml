pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: theme

    property bool dark: true
    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string stateFile: homeDir + "/.local/state/theme/mode"

    // Matte Black (Dark) / Matte Paper (Light) palette
    readonly property color bg: dark ? "#0b0b0c" : "#f8f8fa"
    readonly property color bgTranslucent: dark ? "#ee0b0b0c" : "#eef8f8fa"
    readonly property color surface: dark ? "#141416" : "#ffffff"
    readonly property color surfaceHover: dark ? "#1e1e22" : "#ededf0"
    readonly property color surfaceActive: dark ? "#28282e" : "#e2e2e7"
    readonly property color border: dark ? "#26262c" : "#d4d4dc"
    readonly property color borderActive: dark ? "#52525c" : "#71717a"

    readonly property color text: dark ? "#ececef" : "#111114"
    readonly property color textMuted: dark ? "#8b8b96" : "#52525b"
    readonly property color textDim: dark ? "#565660" : "#8e8e98"

    readonly property color accent: dark ? "#f4f4f6" : "#18181b"
    readonly property color accentText: dark ? "#0b0b0c" : "#fafafa"

    readonly property color ok: dark ? "#86efac" : "#15803d"
    readonly property color warn: dark ? "#fcd34d" : "#b45309"
    readonly property color danger: dark ? "#f87171" : "#dc2626"

    readonly property string fontFamily: "IBM Plex Sans"
    readonly property string fontMono: "IBM Plex Mono"
    readonly property int fontSize: 14
    readonly property int fontSizeSm: 13
    readonly property int fontSizeLg: 15

    readonly property int barHeight: 36
    readonly property int radius: 6
    readonly property int radiusSm: 4

    function applySystemTheme(isDark) {
        const mode = isDark ? "dark" : "light";
        const gscheme = isDark ? "prefer-dark" : "prefer-light";
        const gtkPref = isDark ? "1" : "0";
        const qtPalette = homeDir + "/.config/qt6ct/colors/" + (isDark ? "matte-black.conf" : "matte-light.conf");
        const hyprActive = isDark ? "rgba(e4e4e7cc)" : "rgba(18181bcc)";
        const hyprInactive = isDark ? "rgba(27272acc)" : "rgba(d4d4dccc)";
        const hyprBg = isDark ? "rgb(0b0b0c)" : "rgb(f8f8fa)";
        const barBg = isDark ? "rgb(141416)" : "rgb(ededf0)";
        const barText = isDark ? "rgb(ececef)" : "rgb(111114)";
        const grpLockActive = isDark ? "rgba(fcd34dcc)" : "rgba(b45309cc)";
        const grpLockInactive = isDark ? "rgba(715e24cc)" : "rgba(d9b89ccc)";
        const tabActive = isDark ? "rgb(28282e)" : "rgb(e2e2e7)";
        const tabInactive = isDark ? "rgb(141416)" : "rgb(f4f4f6)";
        const tabTextInactive = isDark ? "rgb(8b8b96)" : "rgb(52525b)";
        const tabTextLockActive = isDark ? "rgb(fcd34d)" : "rgb(b45309)";
        const tabTextLockInactive = isDark ? "rgb(a18b4a)" : "rgb(92623a)";
        const hyprLua = 'hl.config({ general = { col = { active_border = "' + hyprActive + '", inactive_border = "' + hyprInactive + '" } }, group = { col = { border_active = "' + hyprActive + '", border_inactive = "' + hyprInactive + '", border_locked_active = "' + grpLockActive + '", border_locked_inactive = "' + grpLockInactive + '" }, groupbar = { text_color = "' + barText + '", text_color_inactive = "' + tabTextInactive + '", text_color_locked_active = "' + tabTextLockActive + '", text_color_locked_inactive = "' + tabTextLockInactive + '", col = { active = "' + tabActive + '", inactive = "' + tabInactive + '", locked_active = "' + tabActive + '", locked_inactive = "' + tabInactive + '" } } }, misc = { background_color = "' + hyprBg + '" } }); if hl.plugin and hl.plugin.hyprbars then hl.config({ plugin = { hyprbars = { bar_color = "' + barBg + '", col = { text = "' + barText + '" } } } }) end';

        Quickshell.execDetached([
            "sh", "-c",
            'mkdir -p "$(dirname "$1")" && printf "%s\\n" "$2" > "$1"; ' +
            'gsettings set org.gnome.desktop.interface color-scheme "$3" 2>/dev/null || true; ' +
            'for f in "$HOME/.config/gtk-3.0/settings.ini" "$HOME/.config/gtk-4.0/settings.ini"; do ' +
            '  [ -f "$f" ] && sed -i "s/^gtk-application-prefer-dark-theme=.*/gtk-application-prefer-dark-theme=$4/" "$f"; ' +
            'done; ' +
            'if [ -f "$HOME/.config/qt6ct/qt6ct.conf" ]; then ' +
            '  sed -i "s|^color_scheme_path=.*|color_scheme_path=$5|" "$HOME/.config/qt6ct/qt6ct.conf"; ' +
            'fi; ' +
            'hyprctl eval "$6" >/dev/null 2>&1 || true',
            "--", stateFile, mode, gscheme, gtkPref, qtPalette, hyprLua
        ]);
    }

    function setDark(isDark) {
        if (theme.dark === isDark) return;
        theme.dark = isDark;
        applySystemTheme(isDark);
    }

    function toggleMode() {
        setDark(!theme.dark);
    }

    Process {
        id: initProc
        running: true
        command: ["sh", "-c", '[ -f "$1" ] && cat "$1" || true', "--", theme.stateFile]
        stdout: StdioCollector {
            onStreamFinished: {
                const saved = this.text.trim().toLowerCase();
                if (saved === "light") {
                    theme.dark = false;
                    applySystemTheme(false);
                } else if (saved === "dark") {
                    theme.dark = true;
                }
            }
        }
    }
}
