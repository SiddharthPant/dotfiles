import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland

PanelWindow {
    id: popup

    property bool open: false
    property int anchorRightMargin: 10
    property string pendingConfirm: ""

    signal openWallpaperPicker()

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
    WlrLayershell.namespace: "quickshell-power"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore

    HyprlandFocusGrab {
        active: popup.open
        windows: [popup]
        onCleared: popup.open = false
    }

    onOpenChanged: {
        if (!open) {
            pendingConfirm = "";
        }
    }

    readonly property var sessionActions: [
        {
            id: "lock",
            label: "Lock Screen",
            glyph: "󰌾",
            danger: false,
            confirm: false,
            cmd: ["sh", "-c", 'flock -n "${XDG_RUNTIME_DIR:-/tmp}/quickshell-lock.lock" qs -n -p ~/.config/quickshell/LockShell.qml']
        },
        {
            id: "suspend",
            label: "Suspend",
            glyph: "󰤄",
            danger: false,
            confirm: false,
            cmd: ["systemctl", "suspend-then-hibernate"]
        },
        {
            id: "hibernate",
            label: "Hibernate",
            glyph: "󰜗",
            danger: false,
            confirm: false,
            cmd: ["systemctl", "hibernate"]
        },
        {
            id: "logout",
            label: "Log Out",
            glyph: "󰍃",
            danger: true,
            confirm: true,
            cmd: ["uwsm", "stop"]
        },
        {
            id: "reboot",
            label: "Reboot",
            glyph: "󰜉",
            danger: true,
            confirm: true,
            cmd: ["systemctl", "reboot"]
        },
        {
            id: "poweroff",
            label: "Power Off",
            glyph: "󰐥",
            danger: true,
            confirm: true,
            cmd: ["systemctl", "poweroff"]
        }
    ]

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        border.width: 1
        border.color: Theme.borderActive
        radius: Theme.radius

        Keys.onEscapePressed: {
            if (popup.pendingConfirm.length > 0) {
                popup.pendingConfirm = "";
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
            spacing: 12

            // Header
            RowLayout {
                Layout.fillWidth: true
                Text {
                    text: "SESSION"
                    color: Theme.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    font.bold: true
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: Quickshell.env("USER") || "sid"
                    color: Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSm
                }
            }

            // Appearance card (Dark / Light switcher + Wallpaper)
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: appearCol.implicitHeight + 14
                radius: Theme.radiusSm
                color: Theme.surface
                border.width: 1
                border.color: Theme.border

                ColumnLayout {
                    id: appearCol
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        margins: 7
                    }
                    spacing: 6

                    Text {
                        text: "APPEARANCE"
                        color: Theme.textDim
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                    }

                    // Segmented Dark / Light toggle
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            radius: Theme.radiusSm
                            color: Theme.dark ? Theme.accent : (darkMouse.containsMouse ? Theme.surfaceHover : Theme.bg)
                            border.width: 1
                            border.color: Theme.dark ? Theme.accent : Theme.border

                            Row {
                                anchors.centerIn: parent
                                spacing: 5
                                Text {
                                    text: "󰖔"
                                    color: Theme.dark ? Theme.accentText : Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 16
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    text: "Dark"
                                    color: Theme.dark ? Theme.accentText : Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSm
                                    font.bold: Theme.dark
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: darkMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Theme.setDark(true)
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 32
                            radius: Theme.radiusSm
                            color: !Theme.dark ? Theme.accent : (lightMouse.containsMouse ? Theme.surfaceHover : Theme.bg)
                            border.width: 1
                            border.color: !Theme.dark ? Theme.accent : Theme.border

                            Row {
                                anchors.centerIn: parent
                                spacing: 5
                                Text {
                                    text: "󰖨"
                                    color: !Theme.dark ? Theme.accentText : Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 16
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                                Text {
                                    text: "Light"
                                    color: !Theme.dark ? Theme.accentText : Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSm
                                    font.bold: !Theme.dark
                                    anchors.verticalCenter: parent.verticalCenter
                                }
                            }

                            MouseArea {
                                id: lightMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Theme.setDark(false)
                            }
                        }
                    }

                    // Quick wallpaper button
                    Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 32
                        radius: Theme.radiusSm
                        color: wallMouse.containsMouse ? Theme.surfaceHover : Theme.bg
                        border.width: 1
                        border.color: Theme.border

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8

                            Text {
                                text: "󰸉"
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: 16
                            }
                            Text {
                                text: "Wallpaper"
                                color: Theme.text
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSm
                                Layout.fillWidth: true
                            }
                            Text {
                                text: "›"
                                color: Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: 14
                            }
                        }

                        MouseArea {
                            id: wallMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                popup.open = false;
                                popup.openWallpaperPicker();
                            }
                        }
                    }
                }
            }

            // Power & session actions
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4

                Text {
                    text: "POWER"
                    color: Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                }

                Repeater {
                    model: popup.sessionActions
                    Rectangle {
                        required property var modelData
                        readonly property bool confirming: popup.pendingConfirm === modelData.id
                        Layout.fillWidth: true
                        Layout.preferredHeight: 36
                        radius: Theme.radiusSm
                        color: confirming
                            ? Theme.danger
                            : (actMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                        border.width: 1
                        border.color: confirming
                            ? Theme.danger
                            : ((modelData.danger && actMouse.containsMouse) ? Theme.danger : Theme.border)

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 8

                            Text {
                                text: modelData.glyph
                                color: confirming
                                    ? Theme.accentText
                                    : (modelData.danger && actMouse.containsMouse ? Theme.danger : Theme.textMuted)
                                font.family: Theme.fontFamily
                                font.pixelSize: 16
                            }

                            Text {
                                text: confirming ? `Confirm ${modelData.label}?` : modelData.label
                                color: confirming
                                    ? Theme.accentText
                                    : (modelData.danger && actMouse.containsMouse ? Theme.danger : Theme.text)
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSm
                                font.bold: confirming
                                Layout.fillWidth: true
                            }
                        }

                        MouseArea {
                            id: actMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (modelData.confirm && popup.pendingConfirm !== modelData.id) {
                                    popup.pendingConfirm = modelData.id;
                                    return;
                                }
                                popup.pendingConfirm = "";
                                popup.open = false;
                                Quickshell.execDetached(modelData.cmd);
                            }
                        }
                    }
                }
            }
        }
    }
}
