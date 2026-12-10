import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: popup

    property bool open: false
    property int anchorRightMargin: 10
    property var controller: null

    visible: open

    anchors {
        top: true
        right: true
    }

    margins {
        top: Theme.barHeight + 6
        right: Theme.snapEven(Math.max(10, anchorRightMargin))
    }

    implicitWidth: 312
    implicitHeight: Theme.snapEven(contentCol.implicitHeight + 28)
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-keepawake"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore

    HyprlandFocusGrab {
        active: popup.open
        windows: [popup]
        onCleared: popup.open = false
    }

    readonly property bool isActive: controller ? controller.active : false
    readonly property bool isIndefinite: controller ? controller.indefinite : false
    readonly property int totalSecs: controller ? controller.totalSeconds : 0
    readonly property int remSecs: controller ? controller.remainingSeconds : 0

    readonly property var presets: [
        { label: "15 min",     minutes: 15 },
        { label: "30 min",     minutes: 30 },
        { label: "1 hour",     minutes: 60 },
        { label: "2 hours",    minutes: 120 },
        { label: "4 hours",    minutes: 240 },
        { label: "Indefinite", minutes: 0 }
    ]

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
                spacing: 8

                Text {
                    text: popup.isActive ? "󰅶" : "󰛊"
                    color: popup.isActive ? Theme.warn : Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 18
                }

                Text {
                    text: "KEEP AWAKE"
                    color: Theme.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    font.bold: true
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    Layout.preferredHeight: 24
                    Layout.preferredWidth: statusTxt.implicitWidth + 16
                    radius: Theme.radiusSm
                    color: popup.isActive ? Theme.surfaceActive : Theme.surface
                    border.width: 1
                    border.color: popup.isActive ? Theme.warn : Theme.border

                    Text {
                        id: statusTxt
                        anchors.centerIn: parent
                        text: popup.controller ? popup.controller.fullLabel : "Off"
                        color: popup.isActive ? Theme.warn : Theme.textDim
                        font.family: Theme.fontMono
                        font.pixelSize: 11
                        font.bold: popup.isActive
                    }
                }
            }

            // Active status card (progress bar + quick extend + turn off)
            Rectangle {
                visible: popup.isActive
                Layout.fillWidth: true
                implicitHeight: activeCol.implicitHeight + 16
                radius: Theme.radiusSm
                color: Theme.surface
                border.width: 1
                border.color: Theme.warn

                ColumnLayout {
                    id: activeCol
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        margins: 8
                    }
                    spacing: 8

                    Text {
                        Layout.fillWidth: true
                        text: "Auto-lock, display DPMS & sleep are paused"
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 12
                        wrapMode: Text.WordWrap
                    }

                    // Progress bar for timed mode
                    Rectangle {
                        visible: !popup.isIndefinite && popup.totalSecs > 0
                        Layout.fillWidth: true
                        height: 4
                        radius: 2
                        color: Theme.bg

                        Rectangle {
                            height: parent.height
                            radius: 2
                            color: Theme.warn
                            width: parent.width * Math.max(0, Math.min(1, popup.totalSecs > 0 ? popup.remSecs / popup.totalSecs : 0))
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Rectangle {
                            visible: !popup.isIndefinite
                            Layout.preferredWidth: 68
                            Layout.preferredHeight: 30
                            radius: Theme.radiusSm
                            color: ext15Mouse.containsMouse ? Theme.surfaceHover : Theme.bg
                            border.width: 1
                            border.color: Theme.border

                            Text {
                                anchors.centerIn: parent
                                text: "+15m"
                                color: Theme.text
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                            }

                            MouseArea {
                                id: ext15Mouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: if (popup.controller) popup.controller.extendMinutes(15)
                            }
                        }

                        Rectangle {
                            visible: !popup.isIndefinite
                            Layout.preferredWidth: 68
                            Layout.preferredHeight: 30
                            radius: Theme.radiusSm
                            color: ext60Mouse.containsMouse ? Theme.surfaceHover : Theme.bg
                            border.width: 1
                            border.color: Theme.border

                            Text {
                                anchors.centerIn: parent
                                text: "+1h"
                                color: Theme.text
                                font.family: Theme.fontMono
                                font.pixelSize: 12
                            }

                            MouseArea {
                                id: ext60Mouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: if (popup.controller) popup.controller.extendMinutes(60)
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            radius: Theme.radiusSm
                            color: offMouse.containsMouse ? Theme.danger : Theme.bg
                            border.width: 1
                            border.color: offMouse.containsMouse ? Theme.danger : Theme.borderActive

                            Text {
                                anchors.centerIn: parent
                                text: "Turn Off"
                                color: offMouse.containsMouse ? Theme.bg : Theme.text
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSm
                                font.bold: true
                            }

                            MouseArea {
                                id: offMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (popup.controller) popup.controller.disable();
                                    popup.open = false;
                                }
                            }
                        }
                    }
                }
            }

            // Duration preset buttons
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: popup.isActive ? "SWITCH DURATION" : "KEEP AWAKE FOR"
                    color: Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 3
                    rowSpacing: 6
                    columnSpacing: 6

                    Repeater {
                        model: popup.presets

                        delegate: Rectangle {
                            required property var modelData
                            readonly property bool selected: popup.isActive && (
                                (modelData.minutes === 0 && popup.isIndefinite) ||
                                (modelData.minutes > 0 && !popup.isIndefinite && popup.totalSecs === modelData.minutes * 60)
                            )

                            Layout.fillWidth: true
                            Layout.preferredHeight: 36
                            radius: Theme.radiusSm
                            color: selected
                                ? Theme.accent
                                : (presetMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                            border.width: 1
                            border.color: selected ? Theme.accent : Theme.border

                            Text {
                                anchors.centerIn: parent
                                text: modelData.minutes === 0 ? "∞ Indef." : modelData.label
                                color: selected ? Theme.accentText : Theme.text
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSm
                                font.bold: selected
                            }

                            MouseArea {
                                id: presetMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (!popup.controller) return;
                                    if (modelData.minutes === 0) {
                                        popup.controller.enableIndefinite();
                                    } else {
                                        popup.controller.enableForMinutes(modelData.minutes);
                                    }
                                    popup.open = false;
                                }
                            }
                        }
                    }
                }
            }

            // Subtle hint
            Text {
                Layout.fillWidth: true
                text: "Right-click bar icon for instant ∞ toggle"
                color: Theme.textDim
                font.family: Theme.fontFamily
                font.pixelSize: 11
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }
}
