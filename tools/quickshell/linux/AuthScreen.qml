pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell

Item {
    id: root

    property string wallpaperUrl: ""
    property string username: "sid"
    property bool allowUsernameEdit: false
    property bool showPowerActions: false
    property bool busy: false
    property bool failed: false
    property string statusText: ""
    property string promptText: "Password"
    property bool responseVisible: false

    signal submitted(string user, string password)

    function ensureFocus() {
        if (root.busy) return;
        if (root.allowUsernameEdit && userInput.activeFocus) return;
        if (root.Window.window) {
            root.Window.window.requestActivate();
        }
        pwInput.forceActiveFocus();
    }

    function clearAndFocus() {
        pwInput.text = "";
        ensureFocus();
    }

    Component.onCompleted: focusTimer.restart()

    Timer {
        id: focusTimer
        interval: 50
        onTriggered: root.ensureFocus()
    }

    Connections {
        target: root.Window.window
        ignoreUnknownSignals: true
        function onActiveChanged() {
            if (root.Window.window && root.Window.window.active) {
                focusTimer.restart();
            }
        }
        function onVisibleChanged() {
            if (root.Window.window && root.Window.window.visible) {
                focusTimer.restart();
            }
        }
    }

    property date now: new Date()
    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.now = new Date()
    }

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
    }

    Image {
        id: wallImg
        anchors.fill: parent
        source: root.wallpaperUrl
        asynchronous: true
        cache: false
        fillMode: Image.PreserveAspectCrop
        smooth: true
        visible: false
    }

    MultiEffect {
        anchors.fill: parent
        source: wallImg
        visible: root.wallpaperUrl.length > 0 && wallImg.status === Image.Ready
        blurEnabled: true
        blur: 0.72
        blurMax: 32
        brightness: -0.22
    }

    // Subtle scrim so typography and card stay legible over any wallpaper.
    Rectangle {
        anchors.fill: parent
        color: root.wallpaperUrl.length > 0 && wallImg.status === Image.Ready ? Qt.alpha(Theme.bg, 0.28) : "transparent"

        MouseArea {
            anchors.fill: parent
            onPressed: root.ensureFocus()
        }
    }

    ColumnLayout {
        anchors.centerIn: parent
        spacing: 28

        ColumnLayout {
            Layout.alignment: Qt.AlignHCenter
            spacing: 6

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Qt.formatDateTime(root.now, "HH:mm")
                color: Theme.text
                font.family: Theme.fontFamily
                font.pixelSize: 72
                font.weight: Font.Medium
                font.letterSpacing: 2
            }

            Text {
                Layout.alignment: Qt.AlignHCenter
                text: Qt.formatDateTime(root.now, "dddd, MMMM d")
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeLg
                font.letterSpacing: 0.5
            }
        }

        Rectangle {
            Layout.alignment: Qt.AlignHCenter
            Layout.preferredWidth: 340
            Layout.preferredHeight: cardCol.implicitHeight + 36
            radius: 10
            color: Qt.alpha(Theme.bg, 0.85)
            border.width: 1
            border.color: root.failed ? Theme.danger : Theme.borderActive

            Behavior on border.color {
                ColorAnimation { duration: 150 }
            }

            ColumnLayout {
                id: cardCol
                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    margins: 18
                }
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Text {
                        text: "󰀄"
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 14
                    }

                    TextInput {
                        id: userInput
                        Layout.fillWidth: true
                        text: root.username
                        readOnly: !root.allowUsernameEdit || root.busy
                        color: Theme.text
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSize
                        font.bold: true
                        clip: true
                        onTextChanged: root.username = text
                        onAccepted: pwInput.forceActiveFocus()
                        Keys.onTabPressed: event => {
                            pwInput.forceActiveFocus();
                            event.accepted = true;
                        }
                    }

                    Text {
                        visible: root.allowUsernameEdit && !root.busy
                        text: "Tab"
                        color: Theme.textDim
                        font.family: Theme.fontFamily
                        font.pixelSize: 10
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 42
                    radius: Theme.radius
                    color: Qt.alpha(Theme.surface, 0.90)
                    border.width: 1
                    border.color: root.failed
                        ? Theme.danger
                        : (pwInput.activeFocus ? Theme.accent : Theme.border)

                    Behavior on border.color {
                        ColorAnimation { duration: 150 }
                    }

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 8
                        spacing: 6

                        TextInput {
                            id: pwInput
                            focus: true
                            Layout.fillWidth: true
                            Layout.fillHeight: true
                            verticalAlignment: TextInput.AlignVCenter
                            color: Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: (!root.responseVisible && text.length > 0) ? 10 : Theme.fontSize
                            font.letterSpacing: (!root.responseVisible && text.length > 0) ? 5 : 0
                            echoMode: root.responseVisible ? TextInput.Normal : TextInput.Password
                            passwordCharacter: "●"
                            enabled: !root.busy
                            clip: true

                            onActiveFocusChanged: {
                                if (!activeFocus && !root.busy && root.Window.window && root.Window.window.active) {
                                    focusTimer.restart();
                                }
                            }

                            onAccepted: {
                                if (root.busy || text.length === 0) return;
                                const pw = text;
                                text = "";
                                root.submitted(root.username.trim(), pw);
                            }

                            Keys.onEscapePressed: text = ""
                            Keys.onTabPressed: event => {
                                if (root.allowUsernameEdit) {
                                    userInput.forceActiveFocus();
                                    userInput.selectAll();
                                }
                                event.accepted = true;
                            }

                            Text {
                                visible: pwInput.text.length === 0
                                anchors.fill: parent
                                verticalAlignment: Text.AlignVCenter
                                text: root.busy ? "Authenticating..." : root.promptText
                                color: Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSize
                                font.letterSpacing: 0
                            }
                        }

                        Rectangle {
                            Layout.preferredWidth: 26
                            Layout.preferredHeight: 26
                            radius: Theme.radiusSm
                            color: submitMouse.containsMouse && pwInput.text.length > 0
                                ? Theme.surfaceActive
                                : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: root.busy ? "…" : "󰁔"
                                color: pwInput.text.length > 0 ? Theme.text : Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: 13
                            }

                            MouseArea {
                                id: submitMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: pwInput.text.length > 0 ? Qt.PointingHandCursor : Qt.ArrowCursor
                                onClicked: pwInput.accepted()
                            }
                        }
                    }
                }

                Text {
                    visible: root.statusText.length > 0
                    Layout.fillWidth: true
                    text: root.statusText
                    color: root.failed ? Theme.danger : Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSm
                    wrapMode: Text.Wrap
                    horizontalAlignment: Text.AlignHCenter
                }
            }
        }
    }

    RowLayout {
        visible: root.showPowerActions
        anchors {
            bottom: parent.bottom
            horizontalCenter: parent.horizontalCenter
            bottomMargin: 28
        }
        spacing: 12

        Rectangle {
            Layout.preferredWidth: rebootLabel.implicitWidth + 24
            Layout.preferredHeight: 32
            radius: Theme.radius
            color: rebootMouse.containsMouse ? Theme.surfaceActive : Qt.alpha(Theme.bg, 0.80)
            border.width: 1
            border.color: rebootMouse.containsMouse ? Theme.borderActive : Theme.border

            Text {
                id: rebootLabel
                anchors.centerIn: parent
                text: "󰜉  Reboot"
                color: rebootMouse.containsMouse ? Theme.text : Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSm
            }

            MouseArea {
                id: rebootMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Quickshell.execDetached(["systemctl", "reboot"])
            }
        }

        Rectangle {
            Layout.preferredWidth: powerLabel.implicitWidth + 24
            Layout.preferredHeight: 32
            radius: Theme.radius
            color: powerMouse.containsMouse ? Theme.surfaceActive : Qt.alpha(Theme.bg, 0.80)
            border.width: 1
            border.color: powerMouse.containsMouse ? Theme.borderActive : Theme.border

            Text {
                id: powerLabel
                anchors.centerIn: parent
                text: "󰐥  Power Off"
                color: powerMouse.containsMouse ? Theme.text : Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSm
            }

            MouseArea {
                id: powerMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: Quickshell.execDetached(["systemctl", "poweroff"])
            }
        }
    }
}
