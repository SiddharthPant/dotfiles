import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: popup

    property bool open: false
    property int anchorLeftMargin: 10
    property bool confirmKill: false

    property string winAddress: ""
    property string winTitle: ""
    property string winClass: ""
    property bool winFloating: false
    property bool winFullscreen: false
    property bool winPinned: false
    property int winWorkspaceId: -1
    property string winSizeText: ""

    visible: open

    anchors {
        top: true
        left: true
    }

    margins {
        top: Theme.barHeight + 6
        left: Theme.snapEven(Math.max(10, anchorLeftMargin))
    }

    implicitWidth: 320
    implicitHeight: Theme.snapEven(contentCol.implicitHeight + 28)
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-window"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore

    HyprlandFocusGrab {
        active: popup.open
        windows: [popup]
        onCleared: popup.open = false
    }

    Process {
        id: infoProc
        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(this.text || "{}");
                    popup.winAddress = d.address || "";
                    popup.winTitle = d.title || "";
                    popup.winClass = d.class || d.initialClass || "";
                    popup.winFloating = !!d.floating;
                    popup.winFullscreen = !!(d.fullscreen && d.fullscreen !== 0);
                    popup.winPinned = !!d.pinned;
                    popup.winWorkspaceId = d.workspace && d.workspace.id !== undefined ? d.workspace.id : -1;
                    if (d.size && d.size.length === 2) {
                        popup.winSizeText = d.size[0] + "×" + d.size[1];
                    } else {
                        popup.winSizeText = "";
                    }
                } catch (e) {
                    popup.winAddress = "";
                    popup.winTitle = "";
                    popup.winClass = "";
                }
            }
        }
    }

    onOpenChanged: {
        confirmKill = false;
        if (open) {
            infoProc.running = true;
        }
    }

    function runOnWindow(luaAction, closeAfter) {
        if (!winAddress || winAddress.length === 0) return;
        const addr = winAddress.replace(/'/g, "");
        const script = "hl.dispatch(hl.dsp.focus({ window = 'address:" + addr + "' })); " + luaAction;
        if (closeAfter) {
            popup.open = false;
        }
        Quickshell.execDetached(["hyprctl", "eval", script]);
        if (!closeAfter) {
            refreshTimer.restart();
        }
    }

    Timer {
        id: refreshTimer
        interval: 120
        onTriggered: {
            if (popup.open) infoProc.running = true;
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        border.width: 1
        border.color: Theme.borderActive
        radius: Theme.radius

        Keys.onEscapePressed: {
            if (popup.confirmKill) {
                popup.confirmKill = false;
            } else {
                popup.open = false;
            }
        }

        ColumnLayout {
            id: contentCol
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 14
            }
            spacing: 10

            // Header: app class, size & title
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: popup.winClass.length > 0 ? popup.winClass.toUpperCase() : "WINDOW"
                        color: Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                        font.bold: true
                        elide: Text.ElideRight
                        Layout.fillWidth: true
                    }

                    Text {
                        visible: popup.winSizeText.length > 0
                        text: popup.winSizeText
                        color: Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                    }
                }

                Text {
                    visible: popup.winTitle.length > 0
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    text: popup.winTitle
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSm
                }

                // State badges
                Row {
                    visible: popup.winAddress.length > 0
                    spacing: 6
                    Layout.topMargin: 3

                    Rectangle {
                        height: 20
                        width: modeBadge.implicitWidth + 12
                        radius: Theme.radiusSm
                        color: Theme.surface
                        border.width: 1
                        border.color: popup.winFloating ? Theme.borderActive : Theme.border

                        Text {
                            id: modeBadge
                            anchors.centerIn: parent
                            text: popup.winFloating ? "Floating" : "Tiled"
                            color: popup.winFloating ? Theme.text : Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                        }
                    }

                    Rectangle {
                        visible: popup.winFullscreen
                        height: 20
                        width: fsBadge.implicitWidth + 12
                        radius: Theme.radiusSm
                        color: Theme.surfaceActive
                        border.width: 1
                        border.color: Theme.borderActive

                        Text {
                            id: fsBadge
                            anchors.centerIn: parent
                            text: "Fullscreen"
                            color: Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                        }
                    }

                    Rectangle {
                        visible: popup.winPinned
                        height: 20
                        width: pinBadge.implicitWidth + 12
                        radius: Theme.radiusSm
                        color: Theme.surfaceActive
                        border.width: 1
                        border.color: Theme.borderActive

                        Text {
                            id: pinBadge
                            anchors.centerIn: parent
                            text: "Pinned"
                            color: Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
                        }
                    }
                }
            }

            // Empty state if no active window
            Text {
                visible: popup.winAddress.length === 0
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignHCenter
                text: "No active window"
                color: Theme.textDim
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSm
            }

            // Primary window actions
            ColumnLayout {
                visible: popup.winAddress.length > 0
                Layout.fillWidth: true
                spacing: 4

                component ActionRow: Rectangle {
                    property string glyph: ""
                    property string label: ""
                    property string shortcut: ""
                    property bool active: false
                    property bool enabledAction: true
                    property bool danger: false
                    signal triggered()

                    Layout.fillWidth: true
                    implicitHeight: 34
                    radius: Theme.radiusSm
                    opacity: enabledAction ? 1.0 : 0.45
                    color: active
                        ? Theme.surfaceActive
                        : (rowMouse.containsMouse && enabledAction ? Theme.surfaceHover : Theme.surface)
                    border.width: 1
                    border.color: active
                        ? Theme.borderActive
                        : (danger && rowMouse.containsMouse ? Theme.danger : Theme.border)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Text {
                            text: glyph
                            color: danger ? Theme.danger : (active ? Theme.text : Theme.textMuted)
                            font.family: Theme.fontFamily
                            font.pixelSize: 15
                            Layout.preferredWidth: 18
                            horizontalAlignment: Text.AlignHCenter
                        }

                        Text {
                            text: label
                            color: danger ? Theme.danger : Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                            font.bold: active
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }

                        Text {
                            visible: shortcut.length > 0
                            text: shortcut
                            color: Theme.textDim
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                        }
                    }

                    MouseArea {
                        id: rowMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: parent.enabledAction
                        cursorShape: parent.enabledAction ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: parent.triggered()
                    }
                }

                ActionRow {
                    glyph: popup.winFloating ? "󰖯" : "󰖲"
                    label: popup.winFloating ? "Tile Window" : "Float Window"
                    shortcut: "Super+V"
                    active: popup.winFloating
                    onTriggered: popup.runOnWindow("hl.dispatch(hl.dsp.window.float({ action = 'toggle' }))", true)
                }

                ActionRow {
                    glyph: "󰘖"
                    label: "Center Window"
                    enabledAction: popup.winFloating
                    onTriggered: popup.runOnWindow("hl.dispatch(hl.dsp.window.center())", true)
                }

                ActionRow {
                    glyph: "󰊓"
                    label: popup.winFullscreen ? "Exit Fullscreen" : "Fullscreen"
                    shortcut: "Super+F"
                    active: popup.winFullscreen
                    onTriggered: popup.runOnWindow("hl.dispatch(hl.dsp.window.fullscreen({ mode = 'fullscreen', action = 'toggle' }))", true)
                }

                ActionRow {
                    glyph: "󰐃"
                    label: popup.winPinned ? "Unpin Window" : "Pin (Always on Top)"
                    active: popup.winPinned
                    onTriggered: {
                        const cmd = popup.winFloating
                            ? "hl.dispatch(hl.dsp.window.pin())"
                            : "hl.dispatch(hl.dsp.window.float({ action = 'toggle' })); hl.dispatch(hl.dsp.window.pin())";
                        popup.runOnWindow(cmd, true);
                    }
                }

                ActionRow {
                    glyph: "󰯌"
                    label: "Toggle Split Direction"
                    shortcut: "Super+T"
                    enabledAction: !popup.winFloating
                    onTriggered: popup.runOnWindow("hl.dispatch(hl.dsp.layout('togglesplit'))", true)
                }

                ActionRow {
                    glyph: "󰆓"
                    label: "Send to Scratchpad"
                    shortcut: "Super+Shift+S"
                    onTriggered: popup.runOnWindow("hl.dispatch(hl.dsp.window.move({ workspace = 'special:scratch' }))", true)
                }
            }

            // Move to workspace 1..10
            Rectangle {
                visible: popup.winAddress.length > 0
                Layout.fillWidth: true
                implicitHeight: wsCol.implicitHeight + 14
                radius: Theme.radiusSm
                color: Theme.surface
                border.width: 1
                border.color: Theme.border

                ColumnLayout {
                    id: wsCol
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        margins: 8
                    }
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        Text {
                            text: "Move to Workspace"
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 12
                        }
                        Item { Layout.fillWidth: true }
                        Text {
                            text: "Super+Shift+1..0"
                            color: Theme.textDim
                            font.family: Theme.fontMono
                            font.pixelSize: 11
                        }
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 5
                        rowSpacing: 4
                        columnSpacing: 4

                        Repeater {
                            model: 10
                            delegate: Rectangle {
                                required property int index
                                readonly property int wsNum: index + 1
                                readonly property bool isCurrent: popup.winWorkspaceId === wsNum

                                Layout.fillWidth: true
                                implicitHeight: 26
                                radius: Theme.radiusSm
                                color: isCurrent
                                    ? Theme.accent
                                    : (wsBtnMouse.containsMouse ? Theme.surfaceActive : Theme.bg)
                                border.width: 1
                                border.color: isCurrent ? Theme.accent : Theme.border

                                Text {
                                    anchors.centerIn: parent
                                    text: wsNum
                                    color: isCurrent ? Theme.accentText : Theme.text
                                    font.family: Theme.fontMono
                                    font.pixelSize: 12
                                    font.bold: isCurrent
                                }

                                MouseArea {
                                    id: wsBtnMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (!isCurrent) {
                                            popup.runOnWindow("hl.dispatch(hl.dsp.window.move({ workspace = " + wsNum + " }))", true);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Close / Force Kill
            RowLayout {
                visible: popup.winAddress.length > 0
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 34
                    radius: Theme.radiusSm
                    color: closeMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.width: 1
                    border.color: closeMouse.containsMouse ? Theme.danger : Theme.border

                    Row {
                        anchors.centerIn: parent
                        spacing: 6

                        Text {
                            text: "󰅖"
                            color: Theme.danger
                            font.family: Theme.fontFamily
                            font.pixelSize: 15
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: "Close"
                            color: Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: closeMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: popup.runOnWindow("hl.dispatch(hl.dsp.window.close())", true)
                    }
                }

                Rectangle {
                    Layout.preferredWidth: popup.confirmKill ? 148 : 96
                    implicitHeight: 34
                    radius: Theme.radiusSm
                    color: popup.confirmKill
                        ? Theme.danger
                        : (killMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                    border.width: 1
                    border.color: (popup.confirmKill || killMouse.containsMouse) ? Theme.danger : Theme.border

                    Row {
                        anchors.centerIn: parent
                        spacing: 5

                        Text {
                            text: "󰚌"
                            color: popup.confirmKill ? Theme.bg : Theme.danger
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                            anchors.verticalCenter: parent.verticalCenter
                        }

                        Text {
                            text: popup.confirmKill ? "Confirm Kill" : "Kill"
                            color: popup.confirmKill ? Theme.bg : Theme.danger
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                            font.bold: popup.confirmKill
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    MouseArea {
                        id: killMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (popup.confirmKill) {
                                popup.runOnWindow("hl.dispatch(hl.dsp.window.kill())", true);
                            } else {
                                popup.confirmKill = true;
                            }
                        }
                    }
                }
            }
        }
    }
}
