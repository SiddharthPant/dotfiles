import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Widgets

PanelWindow {
    id: popup

    property bool open: false
    property int anchorRightMargin: 10
    property var menuHandle: null
    property var menuStack: []

    readonly property var currentMenu: menuStack.length > 0 ? menuStack[menuStack.length - 1] : menuHandle

    visible: open && currentMenu !== null

    anchors {
        top: true
        right: true
    }

    margins {
        top: Theme.barHeight + 6
        right: Math.max(10, anchorRightMargin)
    }

    implicitWidth: Math.max(190, Math.min(280, contentCol.implicitWidth + 16))
    implicitHeight: Math.max(36, contentCol.implicitHeight + 16)
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-tray-menu"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore

    HyprlandFocusGrab {
        active: popup.open
        windows: [popup]
        onCleared: popup.open = false
    }

    onOpenChanged: {
        if (!open) {
            menuStack = [];
        }
    }

    function openFor(handle, rightMargin) {
        if (open && menuHandle === handle && Math.abs(anchorRightMargin - rightMargin) < 4) {
            open = false;
            return;
        }
        menuStack = [];
        menuHandle = handle;
        anchorRightMargin = rightMargin;
        open = true;
    }

    QsMenuOpener {
        id: menuOpener
        menu: popup.open ? popup.currentMenu : null
    }

    Rectangle {
        anchors.fill: parent
        radius: Theme.radius
        color: Theme.bg
        border.width: 1
        border.color: Theme.border
        focus: popup.open
        Keys.onEscapePressed: {
            if (popup.menuStack.length > 0) {
                popup.menuStack = popup.menuStack.slice(0, -1);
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
                margins: 8
            }
            spacing: 2

            Rectangle {
                visible: popup.menuStack.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: 30
                radius: Theme.radiusSm
                color: backMouse.containsMouse ? Theme.surfaceHover : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 8
                    anchors.rightMargin: 8
                    spacing: 6

                    Text {
                        text: "‹"
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeLg
                    }

                    Text {
                        text: "Back"
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                        font.bold: true
                        Layout.fillWidth: true
                    }
                }

                MouseArea {
                    id: backMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: popup.menuStack = popup.menuStack.slice(0, -1)
                }
            }

            Rectangle {
                visible: popup.menuStack.length > 0
                Layout.fillWidth: true
                Layout.preferredHeight: 1
                Layout.topMargin: 2
                Layout.bottomMargin: 2
                color: Theme.border
            }

            Repeater {
                model: menuOpener.children

                delegate: Item {
                    id: entryItem
                    required property var modelData
                    readonly property bool isSep: modelData.isSeparator

                    Layout.fillWidth: true
                    Layout.preferredHeight: isSep ? 9 : 30
                    implicitWidth: isSep ? 160 : (itemRow.implicitWidth + 16)

                    Rectangle {
                        visible: entryItem.isSep
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: 4
                        anchors.rightMargin: 4
                        height: 1
                        color: Theme.border
                    }

                    Rectangle {
                        visible: !entryItem.isSep
                        anchors.fill: parent
                        radius: Theme.radiusSm
                        color: (itemMouse.containsMouse && entryItem.modelData.enabled)
                            ? Theme.surfaceHover
                            : "transparent"
                        opacity: entryItem.modelData.enabled ? 1.0 : 0.45

                        RowLayout {
                            id: itemRow
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 8

                            Text {
                                visible: entryItem.modelData.buttonType === QsMenuButtonType.CheckBox
                                    || entryItem.modelData.buttonType === QsMenuButtonType.RadioButton
                                text: {
                                    const checked = entryItem.modelData.checkState === Qt.Checked;
                                    if (entryItem.modelData.buttonType === QsMenuButtonType.RadioButton) {
                                        return checked ? "󰄯" : "󰄰";
                                    }
                                    return checked ? "󰄲" : "󰄱";
                                }
                                color: entryItem.modelData.checkState === Qt.Checked ? Theme.accent : Theme.textMuted
                                font.family: "Symbols Nerd Font"
                                font.pixelSize: 14
                            }

                            IconImage {
                                visible: entryItem.modelData.icon && entryItem.modelData.icon.length > 0
                                Layout.preferredWidth: 16
                                Layout.preferredHeight: 16
                                implicitSize: 16
                                source: entryItem.modelData.icon || ""
                            }

                            Text {
                                text: entryItem.modelData.text || ""
                                color: Theme.text
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSize
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                visible: entryItem.modelData.hasChildren
                                text: "›"
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeLg
                            }
                        }

                        MouseArea {
                            id: itemMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: entryItem.modelData.enabled
                            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                if (entryItem.modelData.hasChildren) {
                                    popup.menuStack = popup.menuStack.concat([entryItem.modelData]);
                                } else {
                                    entryItem.modelData.triggered();
                                    popup.open = false;
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
