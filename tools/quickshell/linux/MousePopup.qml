import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: popup

    property bool open: false
    property int anchorRightMargin: 10
    property var mouse: null

    visible: open && mouse && mouse.available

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

    readonly property var dpiPresets: {
        const base = [800, 1200, 1600, 1800, 2400, 3200];
        if (mouse && mouse.dpiStages) {
            for (let i = 0; i < mouse.dpiStages.length; i++) {
                const v = mouse.dpiStages[i];
                if (v > 0 && base.indexOf(v) === -1) base.push(v);
            }
        }
        base.sort((a, b) => a - b);
        return base;
    }

    onOpenChanged: {
        if (open && mouse) mouse.refresh();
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
                    visible: popup.mouse && popup.mouse.battery >= 0
                    text: popup.mouse
                        ? (popup.mouse.charging ? `󱐋 ${popup.mouse.battery}%` : `${popup.mouse.battery}%`)
                        : ""
                    color: {
                        if (!popup.mouse) return Theme.textMuted;
                        if (popup.mouse.charging) return Theme.ok;
                        if (popup.mouse.battery <= 15) return Theme.danger;
                        if (popup.mouse.battery <= 25) return Theme.warn;
                        return Theme.text;
                    }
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
                            text: popup.mouse ? popup.mouse.deviceName : "Razer Mouse"
                            color: Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    Rectangle {
                        visible: popup.mouse && popup.mouse.battery >= 0
                        Layout.fillWidth: true
                        Layout.preferredHeight: 5
                        radius: 3
                        color: Theme.border

                        Rectangle {
                            anchors.left: parent.left
                            anchors.top: parent.top
                            anchors.bottom: parent.bottom
                            width: parent.width * Math.max(0, Math.min(1, (popup.mouse ? popup.mouse.battery : 0) / 100))
                            radius: 2
                            color: {
                                if (!popup.mouse) return Theme.accent;
                                if (popup.mouse.charging) return Theme.ok;
                                if (popup.mouse.battery <= 15) return Theme.danger;
                                if (popup.mouse.battery <= 25) return Theme.warn;
                                return Theme.accent;
                            }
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

                    Rectangle {
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 26
                        radius: Theme.radiusSm
                        color: dpiDecMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                        border.width: 1
                        border.color: Theme.border
                        Text {
                            anchors.centerIn: parent
                            text: "-"
                            color: Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                        }
                        MouseArea {
                            id: dpiDecMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (popup.mouse) popup.mouse.setDpi(popup.mouse.dpi - 100);
                            }
                        }
                    }

                    Text {
                        text: popup.mouse && popup.mouse.dpi > 0 ? `${popup.mouse.dpi}` : "—"
                        color: Theme.text
                        font.family: Theme.fontMono
                        font.pixelSize: Theme.fontSizeSm
                        font.bold: true
                        Layout.preferredWidth: 50
                        horizontalAlignment: Text.AlignHCenter
                    }

                    Rectangle {
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 26
                        radius: Theme.radiusSm
                        color: dpiIncMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                        border.width: 1
                        border.color: Theme.border
                        Text {
                            anchors.centerIn: parent
                            text: "+"
                            color: Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                        }
                        MouseArea {
                            id: dpiIncMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (popup.mouse) popup.mouse.setDpi(popup.mouse.dpi + 100);
                            }
                        }
                    }
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 4
                    rowSpacing: 4
                    columnSpacing: 4

                    Repeater {
                        model: popup.dpiPresets
                        Rectangle {
                            required property int modelData
                            readonly property bool active: popup.mouse && popup.mouse.dpi === modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            radius: Theme.radiusSm
                            color: active ? Theme.accent : (dpiBtnMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                            border.width: 1
                            border.color: active ? Theme.accent : Theme.border

                            Text {
                                anchors.centerIn: parent
                                text: `${modelData}`
                                color: active ? Theme.accentText : Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSm
                                font.bold: active
                            }

                            MouseArea {
                                id: dpiBtnMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (popup.mouse) popup.mouse.setDpi(modelData);
                                }
                            }
                        }
                    }
                }
            }

            // Polling Rate selector
            ColumnLayout {
                Layout.fillWidth: true
                visible: popup.mouse && popup.mouse.supportedPollRates.length > 0
                spacing: 6

                Text {
                    text: "POLLING RATE (HZ)"
                    color: Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                }

                GridLayout {
                    Layout.fillWidth: true
                    columns: 3
                    rowSpacing: 4
                    columnSpacing: 4

                    Repeater {
                        model: popup.mouse ? popup.mouse.supportedPollRates : []
                        Rectangle {
                            required property int modelData
                            readonly property bool active: popup.mouse && popup.mouse.pollRate === modelData
                            Layout.fillWidth: true
                            Layout.preferredHeight: 30
                            radius: Theme.radiusSm
                            color: active ? Theme.accent : (rateMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                            border.width: 1
                            border.color: active ? Theme.accent : Theme.border

                            Text {
                                anchors.centerIn: parent
                                text: `${modelData}`
                                color: active ? Theme.accentText : Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSm
                                font.bold: active
                            }

                            MouseArea {
                                id: rateMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (popup.mouse) popup.mouse.setPollRate(modelData);
                                }
                            }
                        }
                    }
                }
            }

            // Footer
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    Layout.preferredWidth: rgLabel.implicitWidth + 16
                    Layout.preferredHeight: 28
                    radius: Theme.radiusSm
                    color: rgMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.width: 1
                    border.color: Theme.border

                    Text {
                        id: rgLabel
                        anchors.centerIn: parent
                        text: "RazerGenie"
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                    }

                    MouseArea {
                        id: rgMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            popup.open = false;
                            Quickshell.execDetached(["razergenie"]);
                        }
                    }
                }

                Item { Layout.fillWidth: true }

                Rectangle {
                    Layout.preferredWidth: refLabel.implicitWidth + 16
                    Layout.preferredHeight: 28
                    radius: Theme.radiusSm
                    color: refMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.width: 1
                    border.color: Theme.border

                    Text {
                        id: refLabel
                        anchors.centerIn: parent
                        text: "Refresh"
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                    }

                    MouseArea {
                        id: refMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (popup.mouse) popup.mouse.refresh();
                        }
                    }
                }
            }
        }
    }
}
