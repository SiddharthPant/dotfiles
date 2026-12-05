import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets

PanelWindow {
    id: popup

    property bool open: false
    property var trayItem: null
    property int anchorRightMargin: 10
    property var menuStack: []

    readonly property var currentHandle: {
        if (menuStack.length > 0) return menuStack[menuStack.length - 1].handle;
        return trayItem ? trayItem.menu : null;
    }

    readonly property string headerTitle: {
        if (menuStack.length > 0) return menuStack[menuStack.length - 1].title || "Menu";
        if (!trayItem) return "Menu";
        return trayItem.tooltipTitle || trayItem.title || trayItem.id || "Menu";
    }

    visible: open && currentHandle !== null

    anchors {
        top: true
        right: true
    }

    margins {
        top: Theme.barHeight + 6
        right: Math.max(10, anchorRightMargin)
    }

    implicitWidth: 250
    implicitHeight: Math.min(460, Math.max(64, contentCol.implicitHeight + 20))
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-traymenu"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore

    HyprlandFocusGrab {
        active: popup.visible
        windows: [popup]
        onCleared: popup.closeMenu()
    }

    QsMenuOpener {
        id: menuOpener
        menu: popup.open ? popup.currentHandle : null
    }

    function openFor(item, rightMargin) {
        if (!item || !item.hasMenu || !item.menu) return;
        if (popup.open && popup.trayItem === item) {
            closeMenu();
            return;
        }
        popup.menuStack = [];
        popup.trayItem = item;
        popup.anchorRightMargin = rightMargin;
        popup.open = true;
    }

    function closeMenu() {
        popup.open = false;
        popup.menuStack = [];
        popup.trayItem = null;
    }

    function popSubmenu() {
        if (menuStack.length > 0) {
            menuStack = menuStack.slice(0, menuStack.length - 1);
        } else {
            closeMenu();
        }
    }

    onOpenChanged: {
        if (!open) {
            menuStack = [];
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        border.width: 1
        border.color: Theme.borderActive
        radius: Theme.radius

        Keys.onEscapePressed: popup.popSubmenu()

        ColumnLayout {
            id: contentCol
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 10
            }
            spacing: 6

            // Header (with Back button when inside a submenu)
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    visible: popup.menuStack.length > 0
                    Layout.preferredWidth: 22
                    Layout.preferredHeight: 20
                    radius: Theme.radiusSm
                    color: backMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.width: 1
                    border.color: Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: "←"
                        color: Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                    }

                    MouseArea {
                        id: backMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: popup.popSubmenu()
                    }
                }

                Text {
                    text: popup.headerTitle
                    color: Theme.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSm
                    font.bold: true
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: Theme.border
            }

            // Menu items
            ListView {
                id: menuList
                Layout.fillWidth: true
                implicitHeight: Math.min(390, Math.max(28, contentHeight))
                clip: true
                spacing: 2
                model: menuOpener.children

                delegate: Item {
                    required property var modelData
                    width: ListView.view.width
                    height: modelData.isSeparator ? 9 : 28

                    Rectangle {
                        visible: modelData.isSeparator
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 4
                        anchors.rightMargin: 4
                        height: 1
                        color: Theme.border
                    }

                    Rectangle {
                        visible: !modelData.isSeparator
                        anchors.fill: parent
                        radius: Theme.radiusSm
                        color: (modelData.enabled && itemMouse.containsMouse) ? Theme.surfaceHover : "transparent"

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 8

                            // Checkbox / Radio indicator
                            Text {
                                visible: modelData.buttonType !== QsMenuButtonType.None
                                text: {
                                    if (modelData.buttonType === QsMenuButtonType.CheckBox) {
                                        return modelData.checkState === Qt.Checked ? "󰄲" : "󰄱";
                                    }
                                    if (modelData.buttonType === QsMenuButtonType.RadioButton) {
                                        return modelData.checkState === Qt.Checked ? "󰝥" : "󰝦";
                                    }
                                    return "";
                                }
                                color: modelData.checkState === Qt.Checked ? Theme.ok : Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                            }

                            // Optional entry icon
                            IconImage {
                                visible: modelData.icon && modelData.icon.length > 0 && modelData.buttonType === QsMenuButtonType.None
                                implicitSize: 14
                                Layout.preferredWidth: 14
                                Layout.preferredHeight: 14
                                source: modelData.icon || ""
                            }

                            Text {
                                text: (modelData.text || "").replace(/&/g, "")
                                color: modelData.enabled ? Theme.text : Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSm
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                visible: modelData.hasChildren
                                text: "›"
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 14
                            }
                        }

                        MouseArea {
                            id: itemMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: modelData.enabled
                            cursorShape: modelData.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                if (!modelData.enabled) return;
                                if (modelData.hasChildren) {
                                    const next = popup.menuStack.slice();
                                    next.push({
                                        title: (modelData.text || "").replace(/&/g, ""),
                                        handle: modelData
                                    });
                                    popup.menuStack = next;
                                } else {
                                    modelData.triggered();
                                    popup.closeMenu();
                                }
                            }
                        }
                    }
                }
            }

            Text {
                visible: menuList.count === 0
                text: "No menu entries"
                color: Theme.textDim
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSm
                Layout.alignment: Qt.AlignHCenter
                Layout.topMargin: 4
                Layout.bottomMargin: 4
            }
        }
    }
}
