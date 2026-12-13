pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets

PanelWindow {
    id: picker

    property var wallpaper: null
    property bool open: false
    property int selectedIndex: 0
    readonly property int columns: 3

    visible: open

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    color: "#66000000"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-wallpaper-picker"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
    exclusionMode: ExclusionMode.Ignore

    HyprlandFocusGrab {
        active: picker.open
        windows: [picker]
        onCleared: picker.open = false
    }

    function displayName(path) {
        if (!path) return "";
        const prefix = picker.wallpaper ? picker.wallpaper.wallpaperDir + "/" : "";
        if (prefix.length > 1 && path.startsWith(prefix)) {
            return path.slice(prefix.length);
        }
        const slash = path.lastIndexOf("/");
        return slash !== -1 ? path.slice(slash + 1) : path;
    }

    readonly property var filteredWallpapers: {
        const list = picker.wallpaper && picker.wallpaper.wallpapers ? picker.wallpaper.wallpapers : [];
        const q = searchInput.text.trim().toLowerCase();
        if (q.length === 0) return list;
        return list.filter(p => picker.displayName(p).toLowerCase().indexOf(q) !== -1);
    }

    function moveSelection(delta) {
        const count = picker.filteredWallpapers.length;
        if (count === 0) return;
        picker.selectedIndex = (picker.selectedIndex + delta + count) % count;
        grid.positionViewAtIndex(picker.selectedIndex, GridView.Contain);
    }

    function applySelected() {
        const list = picker.filteredWallpapers;
        if (!picker.wallpaper || list.length === 0) return;
        const idx = Math.max(0, Math.min(picker.selectedIndex, list.length - 1));
        picker.wallpaper.setWallpaper(list[idx]);
        picker.open = false;
    }

    onOpenChanged: {
        if (open) {
            searchInput.text = "";
            if (picker.wallpaper) {
                picker.wallpaper.refreshList();
                const idx = picker.filteredWallpapers.indexOf(picker.wallpaper.currentPath);
                picker.selectedIndex = idx >= 0 ? idx : 0;
            } else {
                picker.selectedIndex = 0;
            }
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
        onClicked: picker.open = false
    }

    Rectangle {
        anchors.centerIn: parent
        width: 780
        height: 520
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
            spacing: 10

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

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
                            text: "󰸉"
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 15
                        }

                        TextInput {
                            id: searchInput
                            Layout.fillWidth: true
                            color: Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            clip: true
                            onTextChanged: picker.selectedIndex = 0
                            onAccepted: picker.applySelected()

                            Keys.onEscapePressed: picker.open = false
                            Keys.onRightPressed: event => {
                                if (searchInput.text.length === 0) {
                                    picker.moveSelection(1);
                                    event.accepted = true;
                                }
                            }
                            Keys.onLeftPressed: event => {
                                if (searchInput.text.length === 0) {
                                    picker.moveSelection(-1);
                                    event.accepted = true;
                                }
                            }
                            Keys.onDownPressed: {
                                const count = picker.filteredWallpapers.length;
                                if (count > 0) {
                                    picker.selectedIndex = Math.min(count - 1, picker.selectedIndex + picker.columns);
                                    grid.positionViewAtIndex(picker.selectedIndex, GridView.Contain);
                                }
                            }
                            Keys.onUpPressed: {
                                if (picker.filteredWallpapers.length > 0) {
                                    picker.selectedIndex = Math.max(0, picker.selectedIndex - picker.columns);
                                    grid.positionViewAtIndex(picker.selectedIndex, GridView.Contain);
                                }
                            }
                            Keys.onTabPressed: event => {
                                picker.moveSelection(1);
                                event.accepted = true;
                            }
                            Keys.onBacktabPressed: event => {
                                picker.moveSelection(-1);
                                event.accepted = true;
                            }
                            Keys.onPressed: event => {
                                if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_N) {
                                    picker.moveSelection(1);
                                    event.accepted = true;
                                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_P) {
                                    picker.moveSelection(-1);
                                    event.accepted = true;
                                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_R) {
                                    if (picker.wallpaper) picker.wallpaper.randomWallpaper();
                                    picker.open = false;
                                    event.accepted = true;
                                } else if ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_X) {
                                    if (picker.wallpaper) picker.wallpaper.clearWallpaper();
                                    picker.open = false;
                                    event.accepted = true;
                                }
                            }

                            Text {
                                visible: searchInput.text.length === 0
                                text: "Search ~/Pictures/Wallpapers...  (Ctrl+R: random · Ctrl+X: clear)"
                                color: Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSm
                                elide: Text.ElideRight
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                            }
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: randLabel.implicitWidth + 20
                    Layout.preferredHeight: 36
                    radius: Theme.radiusSm
                    color: randMouse.containsMouse ? Theme.surfaceActive : Theme.surface
                    border.width: 1
                    border.color: Theme.border

                    Text {
                        id: randLabel
                        anchors.centerIn: parent
                        text: "󰒟 Random"
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                    }

                    MouseArea {
                        id: randMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (picker.wallpaper) picker.wallpaper.randomWallpaper();
                            picker.open = false;
                        }
                    }
                }

                Rectangle {
                    Layout.preferredWidth: clearLabel.implicitWidth + 20
                    Layout.preferredHeight: 36
                    radius: Theme.radiusSm
                    color: clearMouse.containsMouse ? Theme.surfaceActive : Theme.surface
                    border.width: 1
                    border.color: Theme.border

                    Text {
                        id: clearLabel
                        anchors.centerIn: parent
                        text: "Clear"
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                    }

                    MouseArea {
                        id: clearMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (picker.wallpaper) picker.wallpaper.clearWallpaper();
                            picker.open = false;
                        }
                    }
                }
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Column {
                    visible: picker.filteredWallpapers.length === 0
                    anchors.centerIn: parent
                    spacing: 6

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "󰸉"
                        color: Theme.textDim
                        font.family: Theme.fontFamily
                        font.pixelSize: 28
                    }

                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: searchInput.text.trim().length > 0
                            ? "No matching wallpapers"
                            : "No wallpapers in ~/Pictures/Wallpapers"
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                    }

                    Text {
                        visible: searchInput.text.trim().length === 0
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "Add .png, .jpg, or .webp images there and reopen"
                        color: Theme.textDim
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                    }
                }

                GridView {
                    id: grid
                    anchors.fill: parent
                    visible: picker.filteredWallpapers.length > 0
                    clip: true
                    cellWidth: Math.floor(width / picker.columns)
                    cellHeight: 160
                    model: picker.filteredWallpapers

                    delegate: Item {
                        id: tile
                        required property string modelData
                        required property int index
                        readonly property bool isSelected: index === picker.selectedIndex
                        readonly property bool isActive: picker.wallpaper && picker.wallpaper.currentPath === modelData

                        width: grid.cellWidth
                        height: grid.cellHeight

                        Rectangle {
                            anchors.fill: parent
                            anchors.margins: 4
                            radius: Theme.radiusSm
                            color: tile.isSelected
                                ? Theme.surfaceActive
                                : (tileMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                            border.width: tile.isSelected ? 2 : 1
                            border.color: tile.isSelected
                                ? Theme.accent
                                : (tile.isActive ? Theme.ok : Theme.border)

                            ColumnLayout {
                                anchors.fill: parent
                                anchors.margins: 6
                                spacing: 6

                                ClippingRectangle {
                                    Layout.fillWidth: true
                                    Layout.fillHeight: true
                                    radius: Theme.radiusSm
                                    color: Theme.bg

                                    Image {
                                        anchors.fill: parent
                                        source: picker.wallpaper ? picker.wallpaper.fileUrl(tile.modelData) : ""
                                        asynchronous: true
                                        fillMode: Image.PreserveAspectCrop
                                        sourceSize.width: 360
                                        smooth: true
                                    }

                                    Rectangle {
                                        visible: tile.isActive
                                        anchors {
                                            top: parent.top
                                            right: parent.right
                                            margins: 6
                                        }
                                        width: activeBadge.implicitWidth + 10
                                        height: 18
                                        radius: Theme.radiusSm
                                        color: Theme.bgTranslucent
                                        border.width: 1
                                        border.color: Theme.ok

                                        Text {
                                            id: activeBadge
                                            anchors.centerIn: parent
                                            text: "ACTIVE"
                                            color: Theme.ok
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 9
                                            font.bold: true
                                        }
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    textFormat: Text.PlainText
                                    text: picker.displayName(tile.modelData)
                                    color: tile.isSelected ? Theme.text : Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSm
                                    elide: Text.ElideMiddle
                                    horizontalAlignment: Text.AlignHCenter
                                }
                            }

                            MouseArea {
                                id: tileMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: picker.selectedIndex = tile.index
                                onClicked: {
                                    picker.selectedIndex = tile.index;
                                    picker.applySelected();
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
