import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Polkit

Item {
    id: root
    visible: false

    PolkitAgent {
        id: agent
    }

    readonly property var flow: agent.flow
    readonly property bool active: agent.isActive && flow !== null

    onActiveChanged: {
        if (active) {
            pwInput.text = "";
            focusTimer.restart();
        }
    }

    Timer {
        id: focusTimer
        interval: 30
        onTriggered: pwInput.forceActiveFocus()
    }

    PanelWindow {
        visible: root.active

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }

        color: "#88000000"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-polkit"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        exclusionMode: ExclusionMode.Ignore

        Rectangle {
            anchors.centerIn: parent
            width: 420
            height: col.implicitHeight + 32
            radius: Theme.radius
            color: Theme.bg
            border.width: 1
            border.color: Theme.borderActive

            ColumnLayout {
                id: col
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    margins: 16
                }
                spacing: 10

                Text {
                    text: "AUTHENTICATION REQUIRED"
                    color: Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    font.bold: true
                }

                Text {
                    text: root.flow ? root.flow.message : ""
                    color: Theme.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }

                Text {
                    visible: text.length > 0
                    text: root.flow ? root.flow.actionId : ""
                    color: Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: 10
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Text {
                    visible: text.length > 0
                    text: root.flow ? root.flow.supplementaryMessage : ""
                    color: root.flow && root.flow.supplementaryIsError ? Theme.danger : Theme.warn
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSm
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }

                Rectangle {
                    visible: root.flow ? root.flow.isResponseRequired : true
                    Layout.fillWidth: true
                    height: 36
                    radius: Theme.radiusSm
                    color: Theme.surface
                    border.width: 1
                    border.color: Theme.borderActive

                    TextInput {
                        id: pwInput
                        anchors.fill: parent
                        anchors.margins: 8
                        color: Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                        echoMode: root.flow && root.flow.responseVisible ? TextInput.Normal : TextInput.Password
                        clip: true

                        onAccepted: {
                            if (root.flow) {
                                root.flow.submit(text);
                                text = "";
                            }
                        }

                        Keys.onEscapePressed: {
                            if (root.flow) root.flow.cancelAuthenticationRequest();
                            text = "";
                        }

                        Text {
                            visible: pwInput.text.length === 0
                            text: root.flow && root.flow.inputPrompt ? root.flow.inputPrompt : "Password..."
                            color: Theme.textDim
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                        }
                    }
                }

                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 4
                    Item { Layout.fillWidth: true }

                    Rectangle {
                        width: 80
                        height: 28
                        radius: Theme.radiusSm
                        color: cancelMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                        border.width: 1
                        border.color: Theme.border

                        Text {
                            anchors.centerIn: parent
                            text: "Cancel"
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                        }

                        MouseArea {
                            id: cancelMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.flow) root.flow.cancelAuthenticationRequest();
                                pwInput.text = "";
                            }
                        }
                    }

                    Rectangle {
                        width: 108
                        height: 28
                        radius: Theme.radiusSm
                        color: Theme.accent

                        Text {
                            anchors.centerIn: parent
                            text: "Authenticate"
                            color: Theme.accentText
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                            font.bold: true
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: pwInput.accepted()
                        }
                    }
                }
            }
        }
    }
}
