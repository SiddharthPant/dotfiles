pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: theme

    property bool dark: true
    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string stateFile: homeDir + "/.local/state/theme/mode"

    // Vanilla Adwaita (Dark / Light) palette
    readonly property color bg: dark ? "#1e1e1e" : "#fafafa"
    readonly property color bgTranslucent: dark ? "#ee1e1e1e" : "#eefafafa"
    readonly property color surface: dark ? "#242424" : "#ffffff"
    readonly property color surfaceHover: dark ? "#303030" : "#ebebeb"
    readonly property color surfaceActive: dark ? "#3c3c3c" : "#deddda"
    readonly property color border: dark ? "#3c3c3c" : "#d5d4d0"
    readonly property color borderActive: dark ? "#626262" : "#9a9996"

    readonly property color text: dark ? "#eeeeec" : "#1e1e1e"
    readonly property color textMuted: dark ? "#9a9996" : "#5e5c64"
    readonly property color textDim: dark ? "#686764" : "#77767b"

    readonly property color accent: "#3584e4"
    readonly property color accentText: "#ffffff"

    readonly property color ok: dark ? "#57e389" : "#26a269"
    readonly property color warn: dark ? "#f8e45c" : "#e5a50a"
    readonly property color danger: dark ? "#ff7b63" : "#e01b24"

    readonly property string fontFamily: "IBM Plex Sans"
    readonly property string fontMono: "IBM Plex Mono"
    readonly property int fontSize: 14
    readonly property int fontSizeSm: 13
    readonly property int fontSizeLg: 15

    readonly property int barHeight: 36
    readonly property int radius: 6
    readonly property int radiusSm: 4

    // Snap PanelWindow margins/dimensions to even logical pixels so fractional
    // scaling (e.g. 1.5x on 4K) lands on exact integer physical pixels.
    function snapEven(v) {
        return Math.ceil(v / 2) * 2;
    }

    function applySystemTheme(isDark) {
        const mode = isDark ? "dark" : "light";
        const gscheme = isDark ? "prefer-dark" : "prefer-light";
        const gtkTheme = isDark ? "adw-gtk3-dark" : "adw-gtk3";
        const gtkPref = isDark ? "1" : "0";
        const qtPalette = homeDir + "/.config/qt6ct/colors/" + (isDark ? "adwaita-dark.conf" : "adwaita-light.conf");
        const qtIcons = isDark ? "breeze-dark" : "breeze";
        const hyprActive = isDark ? "rgba(3584e4cc)" : "rgba(3584e4cc)";
        const hyprInactive = isDark ? "rgba(3c3c3ccc)" : "rgba(d5d4d0cc)";
        const hyprBg = isDark ? "rgb(1e1e1e)" : "rgb(fafafa)";
        const barBg = isDark ? "rgb(242424)" : "rgb(ebebeb)";
        const barText = isDark ? "rgb(eeeeec)" : "rgb(1e1e1e)";
        const grpLockActive = isDark ? "rgba(f8e45ccc)" : "rgba(e5a50acc)";
        const grpLockInactive = isDark ? "rgba(715e24cc)" : "rgba(d9b89ccc)";
        const tabActive = isDark ? "rgb(383838)" : "rgb(deddda)";
        const tabInactive = isDark ? "rgb(242424)" : "rgb(ebebeb)";
        const tabTextInactive = isDark ? "rgb(9a9996)" : "rgb(5e5c64)";
        const tabTextLockActive = isDark ? "rgb(f8e45c)" : "rgb(b45309)";
        const tabTextLockInactive = isDark ? "rgb(a18b4a)" : "rgb(92623a)";
        const hyprLua = 'hl.config({ general = { col = { active_border = "' + hyprActive + '", inactive_border = "' + hyprInactive + '" } }, group = { col = { border_active = "' + hyprActive + '", border_inactive = "' + hyprInactive + '", border_locked_active = "' + grpLockActive + '", border_locked_inactive = "' + grpLockInactive + '" }, groupbar = { text_color = "' + barText + '", text_color_inactive = "' + tabTextInactive + '", text_color_locked_active = "' + tabTextLockActive + '", text_color_locked_inactive = "' + tabTextLockInactive + '", col = { active = "' + tabActive + '", inactive = "' + tabInactive + '", locked_active = "' + tabActive + '", locked_inactive = "' + tabInactive + '" } } }, misc = { background_color = "' + hyprBg + '" } }); if hl.plugin and hl.plugin.hyprbars then hl.config({ plugin = { hyprbars = { bar_color = "' + barBg + '", col = { text = "' + barText + '" } } } }) end';

        Quickshell.execDetached([
            "sh", "-c",
            'mkdir -p "$(dirname "$1")" && printf "%s\\n" "$2" > "$1"; ' +
            'gsettings set org.gnome.desktop.interface color-scheme "$3" 2>/dev/null || true; ' +
            'gsettings set org.gnome.desktop.interface gtk-theme "$8" 2>/dev/null || true; ' +
            'for f in "$HOME/.config/gtk-3.0/settings.ini" "$HOME/.config/gtk-4.0/settings.ini"; do ' +
            '  [ -f "$f" ] && sed -i "s/^gtk-application-prefer-dark-theme=.*/gtk-application-prefer-dark-theme=$4/" "$f"; ' +
            'done; ' +
            '[ -f "$HOME/.config/gtk-3.0/settings.ini" ] && sed -i "s/^gtk-theme-name=.*/gtk-theme-name=$8/" "$HOME/.config/gtk-3.0/settings.ini"; ' +
            'if [ -f "$HOME/.config/qt6ct/qt6ct.conf" ]; then ' +
            '  sed -i -e "s|^color_scheme_path=.*|color_scheme_path=$5|" -e "s|^icon_theme=.*|icon_theme=$6|" "$HOME/.config/qt6ct/qt6ct.conf"; ' +
            'fi; ' +
            'hyprctl eval "$7" >/dev/null 2>&1 || true',
            "--", stateFile, mode, gscheme, gtkPref, qtPalette, qtIcons, hyprLua, gtkTheme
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
