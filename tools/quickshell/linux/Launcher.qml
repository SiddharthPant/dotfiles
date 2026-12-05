import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets

PanelWindow {
    id: launcher

    property bool open: false
    property int selectedIndex: 0
    signal pickColor()
    signal openWallpaperPicker()
    signal nextWallpaper()
    signal previousWallpaper()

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
        { name: "Color Picker",         subtitle: "hyprpicker",                kind: "colorpicker", glyph: "󰈊", cmd: [] },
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
        { name: "Reload Quickshell",    subtitle: "Reload shell QML",          kind: "reload", glyph: "󰑓", cmd: [] },
        { name: "Reboot",               subtitle: "systemctl reboot",          kind: "action", glyph: "󰜉", cmd: ["systemctl", "reboot"] },
        { name: "Power Off",            subtitle: "systemctl poweroff",        kind: "action", glyph: "󰐥", cmd: ["systemctl", "poweroff"] }
    ]

    readonly property var results: {
        const q = queryInput.text.trim().toLowerCase();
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

    function launchSelected() {
        if (results.length === 0) return;
        const idx = Math.max(0, Math.min(selectedIndex, results.length - 1));
        const item = results[idx];
        launcher.open = false;

        if (item.kind === "app" && item.entry) {
            if (item.entry.runInTerminal && item.entry.command && item.entry.command.length > 0) {
                Quickshell.execDetached(["ghostty", "-e"].concat(item.entry.command));
            } else {
                item.entry.execute();
            }
        } else if (item.kind === "colorpicker") {
            launcher.pickColor();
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
            focusTimer.restart();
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
                        onTextChanged: launcher.selectedIndex = 0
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
                            text: "Search apps & commands..."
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

                            IconImage {
                                anchors.fill: parent
                                implicitSize: 20
                                visible: modelData.kind === "app" && modelData.icon.length > 0
                                source: modelData.icon.length > 0 ? Quickshell.iconPath(modelData.icon, true) : ""
                            }

                            Text {
                                anchors.centerIn: parent
                                visible: modelData.kind !== "app" || modelData.icon.length === 0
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
