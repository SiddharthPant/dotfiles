import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: keybindsWin

    property bool open: false
    property var entries: []
    property var categories: ["All"]
    property string activeCategory: "All"
    property int selectedIndex: 0
    property string copiedNotice: ""

    visible: open

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "#66000000"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-keybinds"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore

    HyprlandFocusGrab {
        active: keybindsWin.open
        windows: [keybindsWin]
        onCleared: keybindsWin.open = false
    }

    readonly property string parseScript: [
        "import json, os, re",
        "",
        "path = os.path.expanduser('~/.config/hypr/hyprland.lua')",
        "items = []",
        "vars_map = {}",
        "",
        "def norm_category(comment):",
        "    c = comment.lower()",
        "    if 'volume' in c or 'mute' in c or 'media' in c:",
        "        return 'Audio & Media'",
        "    if 'screenshot' in c:",
        "        return 'Screenshots'",
        "    if 'group' in c or 'tab' in c:",
        "        return 'Tabs & Groups'",
        "    if 'window management' in c:",
        "        return 'Window'",
        "    if 'focus' in c or 'move' in c or 'swap' in c or 'column' in c or 'resize' in c:",
        "        return 'Focus & Layout'",
        "    if 'scratchpad' in c or 'workspace' in c:",
        "        return 'Workspaces'",
        "    if 'scroll' in c or 'mouse' in c:",
        "        return 'Mouse'",
        "    if 'core apps' in c or 'quickshell' in c or 'app' in c:",
        "        return 'Apps & Shell'",
        "    return 'General'",
        "",
        "KEY_LABELS = {",
        "    'SUPER': 'Super',",
        "    'SHIFT': 'Shift',",
        "    'CTRL': 'Ctrl',",
        "    'CONTROL': 'Ctrl',",
        "    'ALT': 'Alt',",
        "    'RETURN': 'Enter',",
        "    'SPACE': 'Space',",
        "    'TAB': 'Tab',",
        "    'BRACKETLEFT': '[',",
        "    'BRACKETRIGHT': ']',",
        "    'ESCAPE': 'Esc',",
        "    'PRINT': 'Print',",
        "    'MOUSE_DOWN': 'Scroll Down',",
        "    'MOUSE_UP': 'Scroll Up',",
        "    'MOUSE:272': 'Left Drag',",
        "    'MOUSE:273': 'Right Drag',",
        "    'MOUSE:275': 'Mouse Back',",
        "    'MOUSE:276': 'Mouse Forward',",
        "    'XF86AUDIORAISEVOLUME': 'Vol +',",
        "    'XF86AUDIOLOWERVOLUME': 'Vol -',",
        "    'XF86AUDIOMUTE': 'Mute',",
        "    'XF86AUDIOMICMUTE': 'Mic Mute',",
        "    'XF86AUDIOPLAY': 'Play',",
        "    'XF86AUDIOPAUSE': 'Pause',",
        "    'XF86AUDIONEXT': 'Next Track',",
        "    'XF86AUDIOPREV': 'Prev Track',",
        "}",
        "",
        "def eval_key_expr(expr):",
        "    parts = [p.strip() for p in expr.split('..')]",
        "    out = ''",
        "    for p in parts:",
        "        if (len(p) >= 2) and ((p[0] == '\"' and p[-1] == '\"') or (p[0] == \"'\" and p[-1] == \"'\")):",
        "            out += p[1:-1]",
        "        elif p in vars_map:",
        "            out += vars_map[p]",
        "        elif p == 'key':",
        "            out += '1..0'",
        "        else:",
        "            out += p",
        "    tokens = [t.strip() for t in out.split('+') if t.strip()]",
        "    return [KEY_LABELS.get(t.upper(), t) for t in tokens]",
        "",
        "def describe_action(act):",
        "    act = act.strip()",
        "    m = re.search(r'hl\\.dsp\\.exec_cmd\\(([\"\\'])(.*?)\\1\\)', act)",
        "    if m:",
        "        cmd = m.group(2).strip()",
        "        if cmd == 'ghostty':",
        "            return 'Open Terminal (Ghostty)', cmd",
        "        if 'launcher toggle' in cmd:",
        "            return 'Toggle App Launcher', cmd",
        "        if 'clipboard toggle' in cmd:",
        "            return 'Open Clipboard History', cmd",
        "        if 'notifications toggleDnd' in cmd:",
        "            return 'Toggle Do Not Disturb', cmd",
        "        if 'notifications toggle' in cmd:",
        "            return 'Notifications & Calendar', cmd",
        "        if 'keybinds toggle' in cmd:",
        "            return 'Keyboard Shortcuts Map', cmd",
        "        if cmd.startswith('firefox'):",
        "            return 'Open Browser (Firefox)', cmd",
        "        if cmd == 'nautilus':",
        "            return 'Open File Manager (Nautilus)', cmd",
        "        if 'LockShell.qml' in cmd:",
        "            return 'Lock Screen', 'Quickshell LockShell'",
        "        if cmd == 'flameshot gui':",
        "            return 'Screenshot (Interactive Region)', cmd",
        "        if cmd.startswith('flameshot full'):",
        "            return 'Screenshot (Full Screen to Clipboard & File)', 'flameshot full'",
        "        if 'wpctl set-volume' in cmd and '5%+' in cmd:",
        "            return 'Volume Up (+5%)', 'PipeWire / wpctl'",
        "        if 'wpctl set-volume' in cmd and '5%-' in cmd:",
        "            return 'Volume Down (-5%)', 'PipeWire / wpctl'",
        "        if 'wpctl set-mute' in cmd and 'SINK' in cmd:",
        "            return 'Mute / Unmute Output Audio', 'PipeWire / wpctl'",
        "        if 'wpctl set-mute' in cmd and 'SOURCE' in cmd:",
        "            return 'Mute / Unmute Microphone', 'PipeWire / wpctl'",
        "        if 'media playPause' in cmd:",
        "            return 'Media Play / Pause', 'MPRIS'",
        "        if 'media next' in cmd:",
        "            return 'Media Next Track', 'MPRIS'",
        "        if 'media previous' in cmd:",
        "            return 'Media Previous Track', 'MPRIS'",
        "        return 'Run: ' + cmd, cmd",
        "",
        "    if 'hl.dsp.window.close' in act:",
        "        return 'Close Active Window', 'window.close'",
        "    if 'hl.dsp.window.fullscreen' in act:",
        "        return 'Toggle Fullscreen', 'window.fullscreen'",
        "    if 'hl.dsp.window.float' in act:",
        "        return 'Toggle Floating Window', 'window.float'",
        "    if 'hl.dsp.window.pseudo' in act:",
        "        return 'Toggle Pseudotile', 'window.pseudo'",
        "    if 'togglesplit' in act:",
        "        return 'Toggle Split Direction (Horizontal / Vertical)', 'dwindle togglesplit'",
        "    if 'consume_or_expel' in act or 'toggle_column_stack' in act:",
        "        return 'Stack / Unstack Window in Column', 'scrolling consume_or_expel'",
        "    if 'swapcol l' in act:",
        "        return 'Move Column Left', 'scrolling swapcol l'",
        "    if 'swapcol r' in act:",
        "        return 'Move Column Right', 'scrolling swapcol r'",
        "    if 'colresize -conf' in act:",
        "        return 'Shrink Column Width (Preset)', 'scrolling colresize -conf'",
        "    if 'colresize +conf' in act:",
        "        return 'Widen Column Width (Preset)', 'scrolling colresize +conf'",
        "    if 'toggle_window_group' in act or 'hl.dsp.group.toggle' in act:",
        "        return 'Toggle Tabbed Group', 'group.toggle'",
        "    if 'hl.dsp.group.lock' in act:",
        "        return 'Lock / Unlock Tabbed Group', 'group.lock'",
        "    if 'hl.dsp.group.next' in act:",
        "        return 'Next Tab in Group', 'group.next'",
        "    if 'hl.dsp.group.prev' in act:",
        "        return 'Previous Tab in Group', 'group.prev'",
        "    if 'hl.dsp.group.move_window' in act and 'false' in act:",
        "        return 'Move Tab Left in Group', 'group.move_window back'",
        "    if 'hl.dsp.group.move_window' in act:",
        "        return 'Move Tab Right in Group', 'group.move_window forward'",
        "    m = re.search(r'group_move\\(\"(\\w+)\"\\)', act)",
        "    if m:",
        "        return f'Merge Into / Pull Out of Group ({m.group(1).title()})', f'group {m.group(1)}'",
        "    if 'hl.dsp.exit' in act or 'uwsm stop' in act:",
        "        return 'Exit Hyprland Session', 'uwsm stop'",
        "    if 'hl.dsp.window.drag' in act:",
        "        return 'Move / Drag Window with Mouse', 'window.drag'",
        "    if 'hl.dsp.window.resize()' in act:",
        "        return 'Resize Window with Mouse', 'window.resize'",
        "    m = re.search(r'hl\\.dsp\\.focus\\(\\{\\s*direction\\s*=\\s*\"(\\w+)\"', act)",
        "    if m:",
        "        return f'Focus Window {m.group(1).title()}', f'focus {m.group(1)}'",
        "    m = re.search(r'hl\\.dsp\\.window\\.move\\(\\{\\s*direction\\s*=\\s*\"(\\w+)\"', act)",
        "    if m:",
        "        return f'Move Window {m.group(1).title()}', f'move {m.group(1)}'",
        "    m = re.search(r'hl\\.dsp\\.window\\.resize\\(\\{\\s*x\\s*=\\s*(-?\\d+)\\s*,\\s*y\\s*=\\s*(-?\\d+)', act)",
        "    if m:",
        "        dx, dy = int(m.group(1)), int(m.group(2))",
        "        if dx < 0: return 'Resize Window Narrower', f'{dx}px width'",
        "        if dx > 0: return 'Resize Window Wider', f'+{dx}px width'",
        "        if dy < 0: return 'Resize Window Shorter', f'{dy}px height'",
        "        if dy > 0: return 'Resize Window Taller', f'+{dy}px height'",
        "    m = re.search(r'toggle_special\\(\"([^\"]+)\"\\)', act)",
        "    if m:",
        "        return f'Toggle Scratchpad ({m.group(1)})', f'special:{m.group(1)}'",
        "    m = re.search(r'workspace\\s*=\\s*\"special:([^\"]+)\"', act)",
        "    if m:",
        "        return f'Send Window to Scratchpad ({m.group(1)})', f'move to special:{m.group(1)}'",
        "    if 'workspace = \"e+1\"' in act:",
        "        return 'Switch to Next Workspace', 'workspace e+1'",
        "    if 'workspace = \"e-1\"' in act:",
        "        return 'Switch to Previous Workspace', 'workspace e-1'",
        "    if 'hl.dsp.focus({ workspace = i })' in act:",
        "        return 'Switch to Workspace 1–10', 'workspaces 1..10'",
        "    if 'hl.dsp.window.move({ workspace = i })' in act:",
        "        return 'Move Active Window to Workspace 1–10', 'move to 1..10'",
        "    return act, ''",
        "",
        "def split_bind_args(inner):",
        "    depth = 0",
        "    quote = None",
        "    esc = False",
        "    for i, ch in enumerate(inner):",
        "        if esc:",
        "            esc = False",
        "            continue",
        "        if quote:",
        "            if ch == '\\\\': esc = True",
        "            elif ch == quote: quote = None",
        "            continue",
        "        if ch in ('\"', \"'\"):",
        "            quote = ch",
        "        elif ch in '({[':",
        "            depth += 1",
        "        elif ch in ')}]':",
        "            depth -= 1",
        "        elif ch == ',' and depth == 0:",
        "            return inner[:i].strip(), inner[i+1:].strip()",
        "    return inner.strip(), ''",
        "",
        "if os.path.isfile(path):",
        "    category = 'General'",
        "    with open(path, 'r', encoding='utf-8') as f:",
        "        for raw_line in f:",
        "            line = raw_line.strip()",
        "            if not line:",
        "                continue",
        "            vm = re.match(r'^local\\s+(\\w+)\\s*=\\s*\"([^\"]+)\"', line)",
        "            if vm:",
        "                vars_map[vm.group(1)] = vm.group(2)",
        "                continue",
        "            if line.startswith('--'):",
        "                comment = line.lstrip('-').strip()",
        "                if comment and 'window rules' in comment.lower():",
        "                    break",
        "                if comment and comment.lower() != 'keybindings':",
        "                    category = norm_category(comment)",
        "                continue",
        "            if line.startswith('hl.bind(') and line.endswith(')'):",
        "                inner = line[len('hl.bind('):-1]",
        "                key_expr, rest = split_bind_args(inner)",
        "                action_expr, _opts = split_bind_args(rest)",
        "                keys = eval_key_expr(key_expr)",
        "                title, detail = describe_action(action_expr)",
        "                cat = 'Mouse' if any(k.startswith('Mouse') or k.startswith('Scroll') or k.endswith('Drag') for k in keys) else category",
        "                key_text = ' + '.join(keys)",
        "                items.append({",
        "                    'category': cat,",
        "                    'keys': keys,",
        "                    'keyText': key_text,",
        "                    'title': title,",
        "                    'detail': detail,",
        "                    'search': f'{cat} {key_text} {title} {detail}'.lower(),",
        "                })",
        "",
        "builtin = [",
        "    ('Shell & Input', ['Caps Lock'], 'Acts as Control (ctrl:nocaps)', 'Hyprland input kb_options'),",
        "    ('Shell & Input', ['Ctrl', 'N'], 'Next Item in Launcher / Shortcuts', 'Quickshell modal navigation'),",
        "    ('Shell & Input', ['Ctrl', 'P'], 'Previous Item in Launcher / Shortcuts', 'Quickshell modal navigation'),",
        "    ('Shell & Input', ['Tab'], 'Cycle Forward in Launcher / Shortcuts', 'Shift+Tab cycles backward'),",
        "    ('Shell & Input', ['= <expr>'], 'Inline Math & Unit Conversion in Launcher', 'qalc · Enter copies result'),",
        "    ('Shell & Input', ['Ctrl', 'D'], 'Delete Selected Clipboard Entry', 'Clipboard History modal'),",
        "    ('Shell & Input', ['Esc'], 'Close Active Quickshell Modal / Popup', 'Quickshell'),",
        "]",
        "for cat, keys, title, detail in builtin:",
        "    key_text = ' + '.join(keys)",
        "    items.append({",
        "        'category': cat,",
        "        'keys': keys,",
        "        'keyText': key_text,",
        "        'title': title,",
        "        'detail': detail,",
        "        'search': f'{cat} {key_text} {title} {detail}'.lower(),",
        "    })",
        "",
        "print(json.dumps(items))",
    ].join("\n")

    Process {
        id: loadProc
        command: ["python3", "-c", keybindsWin.parseScript]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const parsed = JSON.parse(this.text || "[]");
                    keybindsWin.entries = parsed;
                    const cats = ["All"];
                    const seen = { "All": true };
                    for (let i = 0; i < parsed.length; i++) {
                        const c = parsed[i].category;
                        if (c && !seen[c]) {
                            seen[c] = true;
                            cats.push(c);
                        }
                    }
                    keybindsWin.categories = cats;
                    if (!seen[keybindsWin.activeCategory]) {
                        keybindsWin.activeCategory = "All";
                    }
                    keybindsWin.selectedIndex = 0;
                } catch (e) {
                    keybindsWin.entries = [];
                    keybindsWin.categories = ["All"];
                }
            }
        }
    }

    readonly property var filteredEntries: {
        const q = searchInput.text.trim().toLowerCase();
        const tokens = q.length > 0 ? q.split(/\s+/) : [];
        const cat = activeCategory;
        const out = [];
        for (let i = 0; i < entries.length; i++) {
            const item = entries[i];
            if (cat !== "All" && item.category !== cat) continue;
            if (tokens.length > 0) {
                let ok = true;
                for (let t = 0; t < tokens.length; t++) {
                    if (item.search.indexOf(tokens[t]) === -1) {
                        ok = false;
                        break;
                    }
                }
                if (!ok) continue;
            }
            out.push(item);
        }
        return out;
    }

    function moveSelection(delta) {
        const n = filteredEntries.length;
        if (n === 0) return;
        selectedIndex = ((selectedIndex + delta) % n + n) % n;
        bindList.positionViewAtIndex(selectedIndex, ListView.Contain);
    }

    function cycleCategory(delta) {
        const n = categories.length;
        if (n <= 1) return;
        const idx = categories.indexOf(activeCategory);
        const nextIdx = ((idx + delta) % n + n) % n;
        activeCategory = categories[nextIdx];
        selectedIndex = 0;
        bindList.positionViewAtBeginning();
    }

    function copySelected() {
        if (filteredEntries.length === 0) return;
        const idx = Math.max(0, Math.min(selectedIndex, filteredEntries.length - 1));
        const item = filteredEntries[idx];
        const summary = item.keyText + " — " + item.title;
        Quickshell.execDetached(["sh", "-c", 'printf "%s" "$1" | wl-copy', "--", summary]);
        copiedNotice = "Copied: " + item.keyText;
        copiedTimer.restart();
    }

    Timer {
        id: copiedTimer
        interval: 1600
        onTriggered: keybindsWin.copiedNotice = ""
    }

    onOpenChanged: {
        if (open) {
            searchInput.text = "";
            activeCategory = "All";
            selectedIndex = 0;
            copiedNotice = "";
            loadProc.running = true;
            focusTimer.restart();
        }
    }

    Timer {
        id: focusTimer
        interval: 20
        onTriggered: searchInput.forceActiveFocus()
    }

    MouseArea {
        anchors.fill: parent
        onClicked: keybindsWin.open = false
    }

    Rectangle {
        anchors.centerIn: parent
        width: 820
        height: 640
        radius: Theme.radius
        color: Theme.bg
        border.width: 1
        border.color: Theme.borderActive

        MouseArea {
            anchors.fill: parent
        }

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 14
            spacing: 10

            // Header bar
            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                Text {
                    text: "󰌌"
                    color: Theme.text
                    font.family: Theme.fontFamily
                    font.pixelSize: 18
                }

                Text {
                    text: "Keyboard Shortcuts"
                    color: Theme.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeLg
                    font.bold: true
                }

                Rectangle {
                    visible: keybindsWin.copiedNotice.length > 0
                    color: Theme.surfaceActive
                    border.width: 1
                    border.color: Theme.ok
                    radius: Theme.radiusSm
                    implicitHeight: 22
                    implicitWidth: copiedLbl.implicitWidth + 14

                    Text {
                        id: copiedLbl
                        anchors.centerIn: parent
                        text: keybindsWin.copiedNotice
                        color: Theme.ok
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                    }
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: keybindsWin.filteredEntries.length + " / " + keybindsWin.entries.length
                    color: Theme.textMuted
                    font.family: Theme.fontMono
                    font.pixelSize: 12
                }

                Rectangle {
                    color: Theme.surface
                    border.width: 1
                    border.color: Theme.border
                    radius: Theme.radiusSm
                    implicitHeight: 22
                    implicitWidth: escLbl.implicitWidth + 12

                    Text {
                        id: escLbl
                        anchors.centerIn: parent
                        text: "Esc"
                        color: Theme.textMuted
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: keybindsWin.open = false
                    }
                }
            }

            // Search input
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 40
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
                        font.pixelSize: 16
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        color: Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeLg
                        clip: true
                        onTextChanged: {
                            keybindsWin.selectedIndex = 0;
                            bindList.positionViewAtBeginning();
                        }
                        onAccepted: keybindsWin.copySelected()

                        Keys.onEscapePressed: keybindsWin.open = false
                        Keys.onDownPressed: keybindsWin.moveSelection(1)
                        Keys.onUpPressed: keybindsWin.moveSelection(-1)
                        Keys.onTabPressed: event => {
                            keybindsWin.moveSelection(1);
                            event.accepted = true;
                        }
                        Keys.onBacktabPressed: event => {
                            keybindsWin.moveSelection(-1);
                            event.accepted = true;
                        }
                        Keys.onPressed: event => {
                            if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_N) {
                                keybindsWin.moveSelection(1);
                                event.accepted = true;
                            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_P) {
                                keybindsWin.moveSelection(-1);
                                event.accepted = true;
                            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Right) {
                                keybindsWin.cycleCategory(1);
                                event.accepted = true;
                            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_Left) {
                                keybindsWin.cycleCategory(-1);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_PageDown) {
                                keybindsWin.moveSelection(8);
                                event.accepted = true;
                            } else if (event.key === Qt.Key_PageUp) {
                                keybindsWin.moveSelection(-8);
                                event.accepted = true;
                            }
                        }

                        Text {
                            visible: searchInput.text.length === 0
                            text: "Search shortcuts, keys, or actions (e.g. workspace, screenshot, super shift, mouse)..."
                            color: Theme.textDim
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                        }
                    }

                    Text {
                        visible: searchInput.text.length > 0
                        text: "󰅖"
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 15

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                searchInput.text = "";
                                searchInput.forceActiveFocus();
                            }
                        }
                    }
                }
            }

            // Category filter pills
            Flickable {
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                contentWidth: catRow.implicitWidth
                contentHeight: 30
                clip: true

                Row {
                    id: catRow
                    spacing: 6
                    height: 30

                    Repeater {
                        model: keybindsWin.categories

                        delegate: Rectangle {
                            required property string modelData
                            readonly property bool active: keybindsWin.activeCategory === modelData
                            height: 28
                            width: catTxt.implicitWidth + 18
                            radius: Theme.radiusSm
                            color: active
                                ? Theme.accent
                                : (catMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                            border.width: 1
                            border.color: active ? Theme.accent : Theme.border

                            Text {
                                id: catTxt
                                anchors.centerIn: parent
                                text: modelData
                                color: active ? Theme.accentText : Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                                font.bold: active
                            }

                            MouseArea {
                                id: catMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    keybindsWin.activeCategory = modelData;
                                    keybindsWin.selectedIndex = 0;
                                    bindList.positionViewAtBeginning();
                                    searchInput.forceActiveFocus();
                                }
                            }
                        }
                    }
                }
            }

            // Shortcut rows
            ListView {
                id: bindList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: keybindsWin.filteredEntries

                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    readonly property bool isSelected: index === keybindsWin.selectedIndex

                    width: ListView.view.width
                    height: 48
                    radius: Theme.radiusSm
                    color: isSelected
                        ? Theme.surfaceActive
                        : (rowMouse.containsMouse ? Theme.surfaceHover : "transparent")
                    border.width: isSelected ? 1 : 0
                    border.color: Theme.borderActive

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 10

                        // Category pill
                        Rectangle {
                            Layout.preferredWidth: 108
                            Layout.preferredHeight: 22
                            radius: Theme.radiusSm
                            color: Theme.surface
                            border.width: 1
                            border.color: Theme.border

                            Text {
                                anchors.centerIn: parent
                                width: parent.width - 8
                                horizontalAlignment: Text.AlignHCenter
                                elide: Text.ElideRight
                                text: modelData.category
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                            }
                        }

                        // Action title + detail
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1

                            Text {
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: modelData.title
                                color: isSelected ? Theme.text : Theme.text
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSize
                                font.bold: isSelected
                            }

                            Text {
                                visible: modelData.detail && modelData.detail.length > 0
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: modelData.detail
                                color: Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: 11
                            }
                        }

                        // Keycap badges
                        Row {
                            spacing: 4
                            Layout.alignment: Qt.AlignVCenter

                            Repeater {
                                model: modelData.keys

                                delegate: Row {
                                    required property string modelData
                                    required property int index
                                    spacing: 4

                                    Text {
                                        visible: index > 0
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: "+"
                                        color: Theme.textDim
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                    }

                                    Rectangle {
                                        height: 24
                                        width: Math.max(26, capTxt.implicitWidth + 14)
                                        radius: Theme.radiusSm
                                        color: isSelected ? Theme.bg : Theme.surface
                                        border.width: 1
                                        border.color: isSelected ? Theme.borderActive : Theme.border

                                        Text {
                                            id: capTxt
                                            anchors.centerIn: parent
                                            text: modelData
                                            color: isSelected ? Theme.text : Theme.text
                                            font.family: Theme.fontMono
                                            font.pixelSize: 12
                                            font.bold: true
                                        }
                                    }
                                }
                            }
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: keybindsWin.selectedIndex = index
                        onClicked: {
                            keybindsWin.selectedIndex = index;
                            keybindsWin.copySelected();
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: keybindsWin.filteredEntries.length === 0
                    text: "No matching shortcuts"
                    color: Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                }
            }

            // Footer hint bar
            RowLayout {
                Layout.fillWidth: true
                spacing: 14

                Text {
                    text: "↑/↓ · Ctrl+N/P: Navigate"
                    color: Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                }

                Text {
                    text: "Ctrl+←/→: Category"
                    color: Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                }

                Text {
                    text: "Enter: Copy shortcut"
                    color: Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: 12
                }

                Item { Layout.fillWidth: true }

                Text {
                    text: "Source: ~/.config/hypr/hyprland.lua"
                    color: Theme.textDim
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                }
            }
        }
    }
}
