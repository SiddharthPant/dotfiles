pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: popup

    property bool open: false
    property int anchorRightMargin: 10
    required property RazerMouse mouse

    visible: open && mouse.available

    anchors {
        top: true
        right: true
    }

    margins {
        top: Theme.barHeight + 6
        right: Theme.snapEven(Math.max(10, anchorRightMargin))
    }

    implicitWidth: 392
    implicitHeight: Theme.snapEven(contentCol.implicitHeight + 28)
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-mouse"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore

    HyprlandFocusGrab {
        active: popup.visible
        windows: [popup]
        onCleared: popup.open = false
    }

    readonly property var dpiPresets: Array.from(new Set(
        [800, 1200, 1600, 1800, 2400, 3200].concat(mouse.dpiStages.filter(v => v > 0))
    )).sort((a, b) => a - b)

    onOpenChanged: if (open) mouse.refresh()

    component MouseButton: Rectangle {
        id: button

        required property string label
        property bool selected: false
        property color labelColor: Theme.textMuted
        signal clicked()

        Layout.preferredWidth: caption.implicitWidth + 16
        Layout.preferredHeight: 28
        radius: Theme.radiusSm
        color: selected ? Theme.accent : (hover.containsMouse ? Theme.surfaceHover : Theme.surface)
        border.width: 1
        border.color: selected ? Theme.accent : Theme.border

        Text {
            id: caption
            anchors.centerIn: parent
            text: button.label
            color: button.selected ? Theme.accentText : button.labelColor
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSizeSm
            font.bold: button.selected
        }

        MouseArea {
            id: hover
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: button.clicked()
        }
    }

    component Presets: GridLayout {
        id: grid

        required property var choices
        required property int current
        signal picked(int value)

        Layout.fillWidth: true
        rowSpacing: 4
        columnSpacing: 4

        Repeater {
            model: grid.choices
            MouseButton {
                required property int modelData
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.preferredHeight: 30
                label: String(modelData)
                selected: grid.current === modelData
                onClicked: grid.picked(modelData)
            }
        }
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        border.width: 1
        border.color: Theme.borderActive
        radius: Theme.radius

        Keys.onEscapePressed: popup.open = false

        ColumnLayout {
            id: contentCol
            anchors {
                top: parent.top
                left: parent.left
                right: parent.right
                margins: 14
            }
            spacing: 12

            // Header
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: "MOUSE"
                    color: Theme.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    font.bold: true
                }

                Item { Layout.fillWidth: true }

                Text {
                    visible: popup.mouse.battery >= 0
                    text: (popup.mouse.charging ? "󱐋 " : "") + popup.mouse.battery + "%"
                    color: popup.mouse.batteryColor(Theme.text)
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSm
                    font.bold: true
                }
            }

            // Device & Battery card
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: devCol.implicitHeight + 16
                radius: Theme.radiusSm
                color: Theme.surface
                border.width: 1
                border.color: Theme.border

                ColumnLayout {
                    id: devCol
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        margins: 8
                    }
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        Text {
                            text: "󰍽"
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: 17
                        }
                        Text {
                            text: popup.mouse.deviceName
                            textFormat: Text.PlainText
                            color: Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    Rectangle {
                        visible: popup.mouse.battery >= 0
                        Layout.fillWidth: true
                        Layout.preferredHeight: 5
                        radius: 3
                        color: Theme.border

                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: parent.width * Math.max(0, Math.min(1, popup.mouse.battery / 100))
                            radius: 2
                            color: popup.mouse.batteryColor(Theme.accent)
                        }
                    }
                }
            }

            // DPI control
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        text: "DPI"
                        color: Theme.textDim
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                    }

                    Item { Layout.fillWidth: true }

                    MouseButton {
                        label: "-"
                        labelColor: Theme.text
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 26
                        onClicked: popup.mouse.setDpi(popup.mouse.dpi - 100)
                    }

                    Text {
                        text: popup.mouse.dpi > 0 ? String(popup.mouse.dpi) : "—"
                        color: Theme.text
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeSm
                        font.bold: true
                        Layout.preferredWidth: 50
                        horizontalAlignment: Text.AlignHCenter
                    }

                    MouseButton {
                        label: "+"
                        labelColor: Theme.text
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 26
                        onClicked: popup.mouse.setDpi(popup.mouse.dpi + 100)
                    }
                }

                Presets {
                    columns: 4
                    choices: popup.dpiPresets
                    current: popup.mouse.dpi
                    onPicked: value => popup.mouse.setDpi(value)
                }
            }

            // Polling Rate selector
            ColumnLayout {
                Layout.fillWidth: true
                visible: popup.mouse.supportedPollRates.length > 0
                spacing: 6

                Text {
                    text: "POLLING RATE (HZ)"
                    color: Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                }

                Presets {
                    columns: 3
                    choices: popup.mouse.supportedPollRates
                    current: popup.mouse.pollRate
                    onPicked: value => popup.mouse.setPollRate(value)
                }
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                MouseButton {
                    label: "RazerGenie"
                    onClicked: {
                        popup.open = false;
                        Quickshell.execDetached(["razergenie"]);
                    }
                }

                Item { Layout.fillWidth: true }

                MouseButton {
                    label: "Refresh"
                    onClicked: popup.mouse.refresh()
                }
            }
        }
    }
}
