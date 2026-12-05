import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: clipWin

    property bool open: false
    property var entries: []
    property int selectedIndex: 0

    visible: open

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "#66000000"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-clipboard"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore

    HyprlandFocusGrab {
        active: clipWin.open
        windows: [clipWin]
        onCleared: clipWin.open = false
    }

    Process {
        id: listProc
        command: ["cliphist", "list"]
        stdout: StdioCollector {
            onStreamFinished: {
                const raw = this.text.split("\n");
                const out = [];
                for (let i = 0; i < raw.length; i++) {
                    const line = raw[i];
                    if (line.length === 0) continue;
                    const tabIdx = line.indexOf("\t");
                    out.push({
                        raw: line,
                        id: tabIdx !== -1 ? line.slice(0, tabIdx) : "",
                        preview: tabIdx !== -1 ? line.slice(tabIdx + 1) : line
                    });
                }
                clipWin.entries = out;
                clipWin.selectedIndex = 0;
            }
        }
    }

    readonly property var filteredEntries: {
        const q = searchInput.text.trim().toLowerCase();
        if (q.length === 0) return entries.slice(0, 60);
        const out = [];
        for (let i = 0; i < entries.length && out.length < 60; i++) {
            if (entries[i].preview.toLowerCase().indexOf(q) !== -1) {
                out.push(entries[i]);
            }
        }
        return out;
    }

    function activateSelected() {
        if (filteredEntries.length === 0) return;
        const idx = Math.max(0, Math.min(selectedIndex, filteredEntries.length - 1));
        const item = filteredEntries[idx];
        Quickshell.execDetached(["sh", "-c", 'printf "%s\\n" "$1" | cliphist decode | wl-copy', "--", item.raw]);
        clipWin.open = false;
    }

    function deleteSelected() {
        if (filteredEntries.length === 0) return;
        const idx = Math.max(0, Math.min(selectedIndex, filteredEntries.length - 1));
        const item = filteredEntries[idx];
        Quickshell.execDetached(["sh", "-c", 'printf "%s\\n" "$1" | cliphist delete', "--", item.raw]);
        entries = entries.filter(e => e.raw !== item.raw);
        if (selectedIndex >= filteredEntries.length) {
            selectedIndex = Math.max(0, filteredEntries.length - 1);
        }
    }

    onOpenChanged: {
        if (open) {
            searchInput.text = "";
            selectedIndex = 0;
            listProc.running = true;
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
        onClicked: clipWin.open = false
    }

    Rectangle {
        anchors.centerIn: parent
        width: 620
        height: Math.min(480, Math.max(120, 64 + Math.min(filteredEntries.length, 10) * 38))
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

            // Search input
            Rectangle {
                Layout.fillWidth: true
                height: 36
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
                        onAccepted: clipWin.activateSelected()

                        Keys.onEscapePressed: clipWin.open = false
                        Keys.onDownPressed: {
                            if (clipWin.filteredEntries.length > 0) {
                                clipWin.selectedIndex = (clipWin.selectedIndex + 1) % clipWin.filteredEntries.length;
                                clipList.positionViewAtIndex(clipWin.selectedIndex, ListView.Contain);
                            }
                        }
                        Keys.onUpPressed: {
                            if (clipWin.filteredEntries.length > 0) {
                                clipWin.selectedIndex = (clipWin.selectedIndex - 1 + clipWin.filteredEntries.length) % clipWin.filteredEntries.length;
                                clipList.positionViewAtIndex(clipWin.selectedIndex, ListView.Contain);
                            }
                        }
                        Keys.onPressed: event => {
                            if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_J) {
                                if (clipWin.filteredEntries.length > 0) {
                                    clipWin.selectedIndex = (clipWin.selectedIndex + 1) % clipWin.filteredEntries.length;
                                    clipList.positionViewAtIndex(clipWin.selectedIndex, ListView.Contain);
                                }
                                event.accepted = true;
                            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_K) {
                                if (clipWin.filteredEntries.length > 0) {
                                    clipWin.selectedIndex = (clipWin.selectedIndex - 1 + clipWin.filteredEntries.length) % clipWin.filteredEntries.length;
                                    clipList.positionViewAtIndex(clipWin.selectedIndex, ListView.Contain);
                                }
                                event.accepted = true;
                            } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_D) {
                                clipWin.deleteSelected();
                                event.accepted = true;
                            }
                        }

                        Text {
                            visible: searchInput.text.length === 0
                            text: "Clipboard history...  (Enter: copy · Ctrl+D: delete)"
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
                        onClicked: {
                            clipWin.selectedIndex = index;
                            clipWin.activateSelected();
                        }
                    }
                }
            }
        }
    }
}
