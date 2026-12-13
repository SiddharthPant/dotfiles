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

    readonly property var keyLabels: ({
        Return: "Enter", Escape: "Esc", bracketleft: "[", bracketright: "]",
        mouse_down: "Scroll Down", mouse_up: "Scroll Up",
        "mouse:272": "Left Drag", "mouse:273": "Right Drag",
        "mouse:275": "Mouse Back", "mouse:276": "Mouse Forward",
        XF86AudioRaiseVolume: "Vol +", XF86AudioLowerVolume: "Vol -",
        XF86AudioMute: "Mute", XF86AudioMicMute: "Mic Mute",
        XF86AudioPlay: "Play", XF86AudioPause: "Pause",
        XF86AudioNext: "Next Track", XF86AudioPrev: "Prev Track"
    })

    function updateEntries(binds) {
        const rows = [];
        const cats = ["All"];
        function add(category, keys, title, detail = "") {
            if (!cats.includes(category)) cats.push(category);
            const keyText = keys.join(" + ");
            const search = [category, keyText, title, detail].join(" ").toLowerCase();
            rows.push({ category, keys, keyText, title, detail, search });
        }
        for (const bind of binds) {
            const parts = (bind.description || "").split(" | ");
            const category = parts.length > 1 ? parts.shift() : "General";
            const keys = [];
            if (bind.modmask & 64) keys.push("Super");
            if (bind.modmask & 1) keys.push("Shift");
            if (bind.modmask & 4) keys.push("Ctrl");
            if (bind.modmask & 8) keys.push("Alt");
            keys.push(keyLabels[bind.key] || bind.key || ("Code " + bind.keycode));
            const notes = [];
            if (bind.repeat) notes.push("Hold to repeat");
            if (bind.locked) notes.push("Available while locked");
            add(category, keys, parts.join(" | ") || bind.dispatcher, notes.join(" · "));
        }

        const shell = "Shell & Input";
        add(shell, ["Ctrl", "N"], "Next Item", "Launcher / Shortcuts");
        add(shell, ["Ctrl", "P"], "Previous Item", "Launcher / Shortcuts");
        add(shell, ["Tab"], "Cycle Forward", "Shift+Tab cycles backward");
        add(shell, ["= <expr>"], "Math & Unit Conversion", "Launcher · Enter copies result");
        add(shell, ["Enter"], "Paste Clipboard Entry", "Or click");
        add(shell, ["Shift", "Enter"], "Paste Clipboard Entry as Plain Text", "Or Shift+click");
        add(shell, ["Ctrl", "Enter"], "Copy Clipboard Entry Only", "Or right-click");
        add(shell, ["Ctrl", "D"], "Delete Selected Clipboard Entry");
        add(shell, ["Esc"], "Close Active Quickshell Modal / Popup");
        categories = cats;
        entries = rows;
        selectedIndex = 0;
    }

    Process {
        id: loadProc
        command: ["hyprctl", "-j", "binds"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    keybindsWin.updateEntries(JSON.parse(this.text));
                } catch (e) {
                    console.warn("Cannot read Hyprland shortcuts", e);
                    keybindsWin.updateEntries([]);
                }
            }
        }
    }

    readonly property var filteredEntries: {
        const tokens = searchInput.text.trim().toLowerCase().split(/\s+/);
        return entries.filter(item => (activeCategory === "All" || item.category === activeCategory)
            && tokens.every(token => item.search.includes(token)));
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
                        textFormat: Text.PlainText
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
                                textFormat: Text.PlainText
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
                                textFormat: Text.PlainText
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
                                textFormat: Text.PlainText
                                color: Theme.text
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSize
                                font.bold: isSelected
                            }

                            Text {
                                visible: modelData.detail && modelData.detail.length > 0
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                                text: modelData.detail
                                textFormat: Text.PlainText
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
                                            textFormat: Text.PlainText
                                            color: Theme.text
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
                    text: "Hyprland + Quickshell"
                    color: Theme.textDim
                    font.family: Theme.fontMono
                    font.pixelSize: 11
                }
            }
        }
    }
}
