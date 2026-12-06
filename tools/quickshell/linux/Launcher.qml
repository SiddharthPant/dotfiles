import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets

PanelWindow {
    id: launcher

    property bool open: false
    property int selectedIndex: 0
    property string calcExpr: ""
    property string calcPendingExpr: ""
    property string calcRunningExpr: ""
    property string calcResult: ""
    property var iconFallbackMap: ({})
    readonly property bool isCalcMode: queryInput.text.trim().startsWith("=")
    signal pickColor()
    signal openWallpaperPicker()
    signal nextWallpaper()
    signal previousWallpaper()
    signal openKeybinds()
    signal openKeepAwake()

    visible: open

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "#66000000"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-launcher"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore

    HyprlandFocusGrab {
        active: launcher.open
        windows: [launcher]
        onCleared: launcher.open = false
    }

    readonly property var systemActions: [
        { name: "Color Picker",         subtitle: "hyprpicker",                    kind: "colorpicker", glyph: "󰈊", cmd: [] },
        { name: "Keyboard Shortcuts",   subtitle: "Search keybinds & shortcut map", kind: "keybinds",    glyph: "󰌌", cmd: [] },
        { name: "Keep Awake",           subtitle: "Pause screen lock, DPMS & sleep", kind: "keepawake",  glyph: "󰅶", cmd: [] },
        { name: "Toggle Theme",         subtitle: "Switch Dark / Light mode",      kind: "toggle-theme", glyph: "󰔎", cmd: [] },
        { name: "Wallpaper",            subtitle: "Pick desktop wallpaper",    kind: "wallpaper",   glyph: "󰸉", cmd: [] },
        { name: "Next Wallpaper",       subtitle: "Cycle to next wallpaper",     kind: "wallpaper-next",     glyph: "󰒭", cmd: [] },
        { name: "Previous Wallpaper",   subtitle: "Cycle to previous wallpaper", kind: "wallpaper-previous", glyph: "󰒮", cmd: [] },
        { name: "Lock Screen",          subtitle: "quickshell lock",           kind: "action", glyph: "󰌾", cmd: ["sh", "-c", 'flock -n "${XDG_RUNTIME_DIR:-/tmp}/quickshell-lock.lock" qs -n -p ~/.config/quickshell/LockShell.qml'] },
        { name: "Suspend",              subtitle: "suspend-then-hibernate",    kind: "action", glyph: "󰤄", cmd: ["systemctl", "suspend-then-hibernate"] },
        { name: "Hibernate",            subtitle: "systemctl hibernate",       kind: "action", glyph: "󰜗", cmd: ["systemctl", "hibernate"] },
        { name: "Audio Mixer",          subtitle: "wiremix",                   kind: "action", glyph: "󰕾", cmd: ["ghostty", "--class=com.pinaka.tui", "-e", "wiremix"] },
        { name: "Bluetooth",            subtitle: "bluetui",                   kind: "action", glyph: "󰂯", cmd: ["ghostty", "--class=com.pinaka.tui", "-e", "bluetui"] },
        { name: "Network TUI",          subtitle: "nmtui",                     kind: "action", glyph: "󰖩", cmd: ["ghostty", "--class=com.pinaka.tui", "-e", "nmtui"] },
        { name: "System Monitor",       subtitle: "btop",                      kind: "action", glyph: "󰍛", cmd: ["ghostty", "--class=com.pinaka.tui", "-e", "btop"] },
        { name: "GPU Monitor",          subtitle: "nvtop",                     kind: "action", glyph: "󰢮", cmd: ["ghostty", "--class=com.pinaka.tui", "-e", "nvtop"] },
        { name: "Reload Hyprland",      subtitle: "hyprctl reload",            kind: "action", glyph: "󰑓", cmd: ["sh", "-c", 'hyprctl reload && notify-send -a Hyprland -t 2500 "Hyprland Reloaded" "Configuration reloaded"'] },
        { name: "Reload Quickshell",    subtitle: "Reload shell QML",          kind: "reload", glyph: "󰑓", cmd: [] },
        { name: "Reboot",               subtitle: "systemctl reboot",          kind: "action", glyph: "󰜉", cmd: ["systemctl", "reboot"] },
        { name: "Power Off",            subtitle: "systemctl poweroff",        kind: "action", glyph: "󰐥", cmd: ["systemctl", "poweroff"] }
    ]

    readonly property var results: {
        const rawTrimmed = queryInput.text.trim();
        if (rawTrimmed.startsWith("=")) {
            const expr = rawTrimmed.slice(1).trim();
            if (expr.length === 0) {
                return [
                    {
                        kind: "calc-hint",
                        name: "Type a math expression...",
                        subtitle: "e.g. =25*14, =5 km to mi, =100 USD to INR",
                        icon: "",
                        glyph: "󰃬"
                    },
                    {
                        kind: "calc-open",
                        name: "Open Qalculate!",
                        subtitle: "qalculate-qt",
                        icon: "qalculate-qt",
                        glyph: "󰃬",
                        expr: ""
                    }
                ];
            }
            const ready = (calcExpr === expr && calcResult.length > 0);
            return [
                {
                    kind: ready ? "calc-result" : "calc-hint",
                    name: ready ? calcResult : "Calculating...",
                    subtitle: ready ? "Enter to copy · qalc" : "qalc",
                    icon: "",
                    glyph: "󰃬",
                    value: calcResult,
                    expr: expr
                },
                {
                    kind: "calc-open",
                    name: "Open in Qalculate!",
                    subtitle: expr,
                    icon: "qalculate-qt",
                    glyph: "󰃬",
                    expr: expr
                }
            ];
        }

        const q = rawTrimmed.toLowerCase();
        const items = [];

        const apps = DesktopEntries.applications ? DesktopEntries.applications.values : [];
        for (let i = 0; i < apps.length; i++) {
            const app = apps[i];
            if (!app || app.noDisplay) continue;
            const name = app.name || "";
            const sub = app.genericName || app.comment || "";
            const hay = (name + " " + sub + " " + (app.id || "") + " " + (app.keywords ? app.keywords.join(" ") : "")).toLowerCase();

            let score = 0;
            if (q.length === 0) {
                score = 1;
            } else if (name.toLowerCase().startsWith(q)) {
                score = 3;
            } else if (name.toLowerCase().indexOf(q) !== -1) {
                score = 2;
            } else if (hay.indexOf(q) !== -1) {
                score = 1;
            }

            if (score > 0) {
                items.push({
                    kind: "app",
                    name: name,
                    subtitle: sub,
                    icon: app.icon || "",
                    glyph: "",
                    entry: app,
                    score: score
                });
            }
        }

        for (let j = 0; j < systemActions.length; j++) {
            const act = systemActions[j];
            const hay = (act.name + " " + act.subtitle).toLowerCase();
            if (q.length === 0) {
                items.push({
                    kind: act.kind,
                    name: act.name,
                    subtitle: act.subtitle,
                    icon: "",
                    glyph: act.glyph,
                    cmd: act.cmd,
                    score: 0
                });
            } else if (act.name.toLowerCase().startsWith(q)) {
                items.push({
                    kind: act.kind,
                    name: act.name,
                    subtitle: act.subtitle,
                    icon: "",
                    glyph: act.glyph,
                    cmd: act.cmd,
                    score: 3
                });
            } else if (hay.indexOf(q) !== -1) {
                items.push({
                    kind: act.kind,
                    name: act.name,
                    subtitle: act.subtitle,
                    icon: "",
                    glyph: act.glyph,
                    cmd: act.cmd,
                    score: 1
                });
            }
        }

        items.sort((a, b) => {
            if (b.score !== a.score) return b.score - a.score;
            return a.name.localeCompare(b.name);
        });

        return items.slice(0, 40);
    }

    function resolveIcon(name, fallbackMap) {
        if (!name || name.length === 0) return "";
        if (name.startsWith("/")) return "file://" + name;
        const qtPath = Quickshell.iconPath(name, true);
        if (qtPath && qtPath.length > 0) return qtPath;
        const map = fallbackMap || iconFallbackMap;
        const fallback = map[name];
        return fallback ? fallback : "";
    }

    function refreshMissingIcons() {
        if (iconScanProc.running) return;
        const missing = [];
        const seen = {};
        const checkName = name => {
            if (!name || name.length === 0 || name.startsWith("/") || seen[name]) return;
            seen[name] = true;
            const qtPath = Quickshell.iconPath(name, true);
            if ((!qtPath || qtPath.length === 0) && !iconFallbackMap[name]) {
                missing.push(name);
            }
        };

        const apps = DesktopEntries.applications ? DesktopEntries.applications.values : [];
        for (let i = 0; i < apps.length; i++) {
            const app = apps[i];
            if (!app || app.noDisplay) continue;
            checkName(app.icon || "");
        }
        checkName("qalculate-qt");

        if (missing.length === 0) return;

        iconScanProc.command = [
            "python3", "-c",
            "import os, sys\n" +
            "home = os.path.expanduser('~')\n" +
            "roots = [\n" +
            "  os.path.join(home, '.local/share/icons/hicolor'),\n" +
            "  '/usr/share/icons/hicolor',\n" +
            "  '/usr/share/icons/Adwaita',\n" +
            "]\n" +
            "sizes = ['scalable', '512x512', '256x256', '128x128', '64x64', '48x48', '32x32']\n" +
            "exts = ['.svg', '.png', '.xpm']\n" +
            "for name in sys.argv[1:]:\n" +
            "  found = ''\n" +
            "  for r in roots:\n" +
            "    for s in sizes:\n" +
            "      for cat in ('apps', 'legacy', 'categories', 'places', 'status'):\n" +
            "        for ext in exts:\n" +
            "          p = os.path.join(r, s, cat, name + ext)\n" +
            "          if os.path.isfile(p):\n" +
            "            found = p; break\n" +
            "        if found: break\n" +
            "      if found: break\n" +
            "    if found: break\n" +
            "  if not found:\n" +
            "    for base in (os.path.join(home, '.local/share/icons'), '/usr/share/pixmaps'):\n" +
            "      for ext in exts:\n" +
            "        p = os.path.join(base, name + ext)\n" +
            "        if os.path.isfile(p):\n" +
            "          found = p; break\n" +
            "      if found: break\n" +
            "  if found:\n" +
            "    print(name + '\\tfile://' + found)\n"
        ].concat(missing);
        iconScanProc.running = true;
    }

    Process {
        id: iconScanProc
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.split("\n");
                const next = Object.assign({}, launcher.iconFallbackMap);
                let changed = false;
                for (let i = 0; i < lines.length; i++) {
                    const line = lines[i].trim();
                    if (line.length === 0) continue;
                    const tab = line.indexOf("\t");
                    if (tab === -1) continue;
                    const key = line.slice(0, tab);
                    const val = line.slice(tab + 1);
                    if (next[key] !== val) {
                        next[key] = val;
                        changed = true;
                    }
                }
                if (changed) {
                    launcher.iconFallbackMap = next;
                }
            }
        }
    }

    Component.onCompleted: refreshMissingIcons()

    function scheduleCalc() {
        const trimmed = queryInput.text.trim();
        if (!trimmed.startsWith("=")) {
            calcDebounce.stop();
            calcPendingExpr = "";
            calcExpr = "";
            calcResult = "";
            return;
        }
        const expr = trimmed.slice(1).trim();
        calcPendingExpr = expr;
        if (expr.length === 0) {
            calcDebounce.stop();
            calcExpr = "";
            calcResult = "";
            return;
        }
        calcDebounce.restart();
    }

    function runCalc(expr) {
        if (!expr || expr.length === 0) return;
        calcRunningExpr = expr;
        calcProc.command = [
            "qalc", "-t",
            "-s", "color 0",
            "-s", "update_exchange_rates 0",
            "-m", "500",
            "--", expr
        ];
        calcProc.running = true;
    }

    Timer {
        id: calcDebounce
        interval: 80
        onTriggered: {
            if (launcher.calcPendingExpr.length > 0 && !calcProc.running) {
                launcher.runCalc(launcher.calcPendingExpr);
            }
        }
    }

    Process {
        id: calcProc
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.trim().split("\n").filter(l => l.trim().length > 0);
                const out = lines.length > 0 ? lines[lines.length - 1].trim() : "";
                if (launcher.calcRunningExpr === launcher.calcPendingExpr && launcher.isCalcMode) {
                    launcher.calcExpr = launcher.calcRunningExpr;
                    launcher.calcResult = out;
                }
                if (launcher.isCalcMode && launcher.calcPendingExpr.length > 0 && launcher.calcPendingExpr !== launcher.calcRunningExpr) {
                    launcher.runCalc(launcher.calcPendingExpr);
                }
            }
        }
    }

    function launchSelected() {
        if (results.length === 0) return;
        const idx = Math.max(0, Math.min(selectedIndex, results.length - 1));
        const item = results[idx];
        if (item.kind === "calc-hint") return;
        launcher.open = false;

        if (item.kind === "calc-result") {
            const copyText = (item.value || "").replace(/\u2212/g, "-");
            Quickshell.execDetached(["sh", "-c", 'printf "%s" "$1" | wl-copy', "--", copyText]);
            Quickshell.execDetached([
                "notify-send",
                "-a", "Calculator",
                "-t", "2500",
                "Result Copied",
                (item.expr ? item.expr + " = " : "") + item.value
            ]);
        } else if (item.kind === "calc-open") {
            const cmd = (item.expr && item.expr.length > 0)
                ? ["qalculate-qt", "--", item.expr]
                : ["qalculate-qt"];
            Quickshell.execDetached(cmd);
        } else if (item.kind === "app" && item.entry) {
            if (item.entry.runInTerminal && item.entry.command && item.entry.command.length > 0) {
                Quickshell.execDetached(["ghostty", "-e"].concat(item.entry.command));
            } else {
                item.entry.execute();
            }
        } else if (item.kind === "colorpicker") {
            launcher.pickColor();
        } else if (item.kind === "keybinds") {
            launcher.openKeybinds();
        } else if (item.kind === "keepawake") {
            launcher.openKeepAwake();
        } else if (item.kind === "toggle-theme") {
            Theme.toggleMode();
        } else if (item.kind === "wallpaper") {
            launcher.openWallpaperPicker();
        } else if (item.kind === "wallpaper-next") {
            launcher.nextWallpaper();
        } else if (item.kind === "wallpaper-previous") {
            launcher.previousWallpaper();
        } else if (item.kind === "reload") {
            Quickshell.reload(false);
        } else if (item.cmd && item.cmd.length > 0) {
            Quickshell.execDetached(item.cmd);
        }
    }

    onOpenChanged: {
        if (open) {
            queryInput.text = "";
            selectedIndex = 0;
            calcDebounce.stop();
            calcPendingExpr = "";
            calcExpr = "";
            calcResult = "";
            refreshMissingIcons();
            focusTimer.restart();
        } else {
            calcDebounce.stop();
            calcPendingExpr = "";
            calcExpr = "";
            calcResult = "";
        }
    }

    Timer {
        id: focusTimer
        interval: 20
        onTriggered: queryInput.forceActiveFocus()
    }

    MouseArea {
        anchors.fill: parent
        onClicked: launcher.open = false
    }

    Rectangle {
        anchors.centerIn: parent
        width: 560
        height: Math.min(480, Math.max(120, 68 + Math.min(results.length, 9) * 42))
        radius: Theme.radius
        color: Theme.bg
        border.width: 1
        border.color: Theme.borderActive

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            // Search box
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                radius: Theme.radiusSm
                color: Theme.surface
                border.width: 1
                border.color: Theme.borderActive

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 8

                    Text {
                        text: "󰍉"
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 15
                    }

                    TextInput {
                        id: queryInput
                        Layout.fillWidth: true
                        color: Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeLg
                        clip: true
                        onTextChanged: {
                            launcher.selectedIndex = 0;
                            launcher.scheduleCalc();
                        }
                        onAccepted: launcher.launchSelected()

                        Keys.onEscapePressed: launcher.open = false
                        Keys.onDownPressed: {
                            if (launcher.results.length > 0) {
                                launcher.selectedIndex = (launcher.selectedIndex + 1) % launcher.results.length;
                                resultList.positionViewAtIndex(launcher.selectedIndex, ListView.Contain);
                            }
                        }
                        Keys.onUpPressed: {
                            if (launcher.results.length > 0) {
                                launcher.selectedIndex = (launcher.selectedIndex - 1 + launcher.results.length) % launcher.results.length;
                                resultList.positionViewAtIndex(launcher.selectedIndex, ListView.Contain);
                            }
                        }
                        Keys.onTabPressed: event => {
                            if (launcher.results.length > 0) {
                                launcher.selectedIndex = (launcher.selectedIndex + 1) % launcher.results.length;
                                resultList.positionViewAtIndex(launcher.selectedIndex, ListView.Contain);
                            }
                            event.accepted = true;
                        }
                        Keys.onBacktabPressed: event => {
                            if (launcher.results.length > 0) {
                                launcher.selectedIndex = (launcher.selectedIndex - 1 + launcher.results.length) % launcher.results.length;
                                resultList.positionViewAtIndex(launcher.selectedIndex, ListView.Contain);
                            }
                            event.accepted = true;
                        }
                        Keys.onPressed: event => {
                            if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_N) {
                                if (launcher.results.length > 0) {
                                    launcher.selectedIndex = (launcher.selectedIndex + 1) % launcher.results.length;
                                    resultList.positionViewAtIndex(launcher.selectedIndex, ListView.Contain);
                                }
                                event.accepted = true;
                            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_P) {
                                if (launcher.results.length > 0) {
                                    launcher.selectedIndex = (launcher.selectedIndex - 1 + launcher.results.length) % launcher.results.length;
                                    resultList.positionViewAtIndex(launcher.selectedIndex, ListView.Contain);
                                }
                                event.accepted = true;
                            }
                        }

                        Text {
                            visible: queryInput.text.length === 0
                            text: "Search apps, commands, or =math..."
                            color: Theme.textDim
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeLg
                        }
                    }
                }
            }

            ListView {
                id: resultList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: launcher.results

                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    height: 38
                    radius: Theme.radiusSm
                    color: index === launcher.selectedIndex
                        ? Theme.surfaceActive
                        : (itemMouse.containsMouse ? Theme.surfaceHover : "transparent")
                    border.width: index === launcher.selectedIndex ? 1 : 0
                    border.color: Theme.borderActive

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 10

                        Item {
                            Layout.preferredWidth: 20
                            Layout.preferredHeight: 20
                            readonly property string resolvedIcon: (modelData.kind === "app" || modelData.kind === "calc-open")
                                ? launcher.resolveIcon(modelData.icon || "", launcher.iconFallbackMap)
                                : ""

                            IconImage {
                                anchors.fill: parent
                                implicitSize: 20
                                visible: parent.resolvedIcon.length > 0
                                source: parent.resolvedIcon
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: parent.resolvedIcon.length === 0
                                text: modelData.glyph || "󰣆"
                                color: index === launcher.selectedIndex ? Theme.text : Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 15
                            }
                        }

                        Text {
                            text: modelData.name
                            color: index === launcher.selectedIndex ? Theme.text : Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            font.bold: index === launcher.selectedIndex
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: modelData.subtitle && modelData.subtitle.length > 0
                            text: modelData.subtitle || ""
                            color: Theme.textDim
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                            horizontalAlignment: Text.AlignRight
                        }
                    }

                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: launcher.selectedIndex = index
                        onClicked: {
                            launcher.selectedIndex = index;
                            launcher.launchSelected();
                        }
                    }
                }
            }
        }
    }
}
