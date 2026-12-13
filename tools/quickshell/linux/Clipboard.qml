import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: clipWin

    property bool open: false
    property int anchorRightMargin: 10
    property var entries: []
    property int selectedIndex: 0

    property var target: null
    property string pending: ""
    property string error: ""
    visible: open && target !== null

    anchors {
        top: true
        right: true
    }

    margins {
        top: Theme.barHeight + 6
        right: Theme.snapEven(Math.max(10, Math.min(anchorRightMargin, screen.width - implicitWidth - 10)))
    }

    implicitWidth: Math.min(500, screen.width - 20)
    implicitHeight: 92 + Math.max(1, Math.min(filteredEntries.length, 10)) * 38
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-clipboard"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore

    HyprlandFocusGrab {
        active: clipWin.visible
        windows: [clipWin]
        onCleared: clipWin.open = false
    }

    // Snapshot the recipient before the keyboard-exclusive layer takes focus.
    Process {
        id: recipient
        command: ["hyprctl", "-j", "activewindow"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const w = JSON.parse(this.text);
                    clipWin.target = { stableId: w.stableId, class: w.class };
                }
                catch (e) { clipWin.target = {}; }
            }
        }
    }

    Process {
        id: listProc
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (!clipWin.open) return;
                clipWin.entries = this.text.split("\n").filter(s => /^\d+\t/.test(s)).map(s => {
                    const tab = s.indexOf("\t");
                    return { id: s.slice(0, tab), preview: s.slice(tab + 1) };
                });
                clipWin.selectedIndex = Math.min(clipWin.selectedIndex, Math.max(0, clipWin.filteredEntries.length - 1));
            }
        }
    }

    Process {
        id: bridge
        running: true
        stdinEnabled: true
        command: ["sh", Quickshell.shellPath("clipboard.sh")]
        stdout: SplitParser {
            onRead: result => {
                const action = clipWin.pending;
                clipWin.pending = "";
                if (!action || !clipWin.open || action === "cancel") return;
                if (result !== "ok") { clipWin.error = result; return; }
                if (action === "delete") { listProc.running = true; return; }
                clipWin.open = false;
                if (action === "paste") paste.restart();
            }
        }
        onExited: {
            clipWin.pending = "";
            clipWin.error = "Clipboard helper stopped";
        }
    }

    Timer {
        id: paste
        interval: 80
        onTriggered: {
            const w = clipWin.target;
            if (clipWin.open || !w || !/^[a-f0-9]+$/i.test(w.stableId)) return;
            const terminal = /ghostty|^com\.pinaka\.tui$|^kitty$|alacritty|wezterm|konsole|^foot$|gnome.terminal/i.test(w.class);
            const mods = terminal ? "CTRL SHIFT" : "CTRL";
            Hyprland.dispatch(`function()
                local w = hl.get_active_window()
                if w and w.stable_id == "${w.stableId}" then
                    hl.dispatch(hl.dsp.send_shortcut({ mods = "${mods}", key = "v", window = w }))
                end
            end`);
        }
    }

    readonly property var filteredEntries: {
        const q = searchInput.text.trim().toLowerCase();
        return entries.filter(item => item.preview.toLowerCase().includes(q)).slice(0, 60);
    }

    function moveSelection(delta) {
        const count = filteredEntries.length;
        if (!count) return;
        selectedIndex = (selectedIndex + delta + count) % count;
        clipList.positionViewAtIndex(selectedIndex, ListView.Contain);
    }

    function choose(modifiers, action = "paste") {
        const item = filteredEntries[selectedIndex];
        if (!item || pending || listProc.running) return;
        if (!bridge.running) { error = "Clipboard helper unavailable"; return; }
        error = "";
        pending = action;
        const mode = action === "delete" ? "delete" : (modifiers & Qt.ShiftModifier ? "plain" : "copy");
        bridge.write(mode + " " + item.id + "\n");
    }

    onOpenChanged: {
        if (open) {
            paste.stop();
            target = null;
            recipient.running = true;
            searchInput.text = "";
            error = "";
            selectedIndex = 0;
            listProc.running = true;
        } else {
            if (pending) pending = "cancel";
            entries = [];
        }
    }
    onVisibleChanged: if (visible) Qt.callLater(() => searchInput.forceActiveFocus())

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius
        color: Theme.bg
        border.width: 1
        border.color: Theme.borderActive

        ColumnLayout {
            anchors.fill: parent
            anchors.margins: 12
            spacing: 8

            // Search input
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 36
                radius: Theme.radiusSm
                color: Theme.surface
                border.width: 1
                border.color: Theme.borderActive

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 10
                    anchors.rightMargin: 10
                    spacing: 8

                    Text {
                        text: "󰅌"
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                    }

                    TextInput {
                        id: searchInput
                        Layout.fillWidth: true
                        color: Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                        clip: true
                        onTextChanged: clipWin.selectedIndex = 0
                        Keys.onPressed: event => {
                            const ctrl = event.modifiers & Qt.ControlModifier;
                            if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter)
                                clipWin.choose(event.modifiers, ctrl ? "copy" : "paste");
                            else if (event.key === Qt.Key_Escape) clipWin.open = false;
                            else if (event.key === Qt.Key_Down || (ctrl && event.key === Qt.Key_J)) clipWin.moveSelection(1);
                            else if (event.key === Qt.Key_Up || (ctrl && event.key === Qt.Key_K)) clipWin.moveSelection(-1);
                            else if (ctrl && event.key === Qt.Key_D) clipWin.choose(0, "delete");
                            else return;
                            event.accepted = true;
                        }

                        Text {
                            visible: searchInput.text.length === 0
                            text: "Search clipboard history…"
                            color: Theme.textDim
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                        }
                    }
                }
            }

            ListView {
                id: clipList
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true
                spacing: 4
                model: clipWin.filteredEntries

                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    height: 34
                    radius: Theme.radiusSm
                    color: index === clipWin.selectedIndex
                        ? Theme.surfaceActive
                        : (rowMouse.containsMouse ? Theme.surfaceHover : "transparent")
                    border.width: index === clipWin.selectedIndex ? 1 : 0
                    border.color: Theme.borderActive

                    Text {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        textFormat: Text.PlainText
                        text: modelData.preview
                        color: index === clipWin.selectedIndex ? Theme.text : Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: clipWin.selectedIndex = index
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => {
                            clipWin.selectedIndex = index;
                            clipWin.choose(mouse.modifiers, mouse.button === Qt.RightButton ? "copy" : "paste");
                        }
                    }
                }
            }
            Text {
                Layout.alignment: Qt.AlignHCenter
                text: clipWin.error || (clipWin.filteredEntries.length
                    ? "Enter  Paste     Shift+Enter  Plain text     Ctrl+Enter  Copy only     Ctrl+D  Delete"
                    : "No clipboard entries")
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSm
                color: clipWin.error ? Theme.danger : Theme.textMuted
            }
        }
    }
}
