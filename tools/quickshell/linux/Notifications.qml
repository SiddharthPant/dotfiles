pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications

Item {
    id: root
    visible: false

    property var activeToasts: []

    NotificationServer {
        id: server
        keepOnReload: true
        bodySupported: true
        actionsSupported: true
        imageSupported: true
        extraHints: ["x-quickshell-color"]

        onNotification: notif => {
            notif.tracked = true;
            const list = root.activeToasts.slice();
            list.unshift(notif);
            if (list.length > 5) list.pop();
            root.activeToasts = list;
        }
    }

    function removeToast(notif) {
        root.activeToasts = root.activeToasts.filter(n => n !== notif);
    }

    PanelWindow {
        id: toastWin
        visible: root.activeToasts.length > 0

        anchors {
            top: true
            right: true
        }

        margins {
            top: Theme.barHeight + 10
            right: 12
        }

        implicitWidth: 340
        implicitHeight: toastCol.implicitHeight + 4
        color: "transparent"

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-notifications"
        exclusionMode: ExclusionMode.Ignore

        Column {
            id: toastCol
            width: parent.width
            spacing: 8

            Repeater {
                model: root.activeToasts

                Rectangle {
                    id: card
                    required property var modelData
                    readonly property string swatchColor: {
                        const c = modelData.hints && modelData.hints["x-quickshell-color"];
                        return (typeof c === "string" && /^#[0-9a-fA-F]{6}$/.test(c)) ? c : "";
                    }
                    width: toastCol.width
                    height: cardBody.implicitHeight + 20
                    radius: Theme.radius
                    color: Theme.bg
                    border.width: 1
                    border.color: modelData.urgency === NotificationUrgency.Critical
                        ? Theme.danger
                        : Theme.borderActive

                    Connections {
                        target: card.modelData
                        function onClosed() {
                            root.removeToast(card.modelData);
                        }
                    }

                    Timer {
                        id: expireTimer
                        running: !cardMouse.containsMouse && card.modelData.urgency !== NotificationUrgency.Critical
                        interval: {
                            if (card.modelData.expireTimeout > 0) return card.modelData.expireTimeout * 1000;
                            return card.modelData.urgency === NotificationUrgency.Low ? 3000 : 5000;
                        }
                        onTriggered: {
                            card.modelData.expire();
                            root.removeToast(card.modelData);
                        }
                    }

                    // Left urgency accent bar
                    Rectangle {
                        width: 3
                        anchors {
                            top: parent.top
                            bottom: parent.bottom
                            left: parent.left
                            topMargin: 6
                            bottomMargin: 6
                            leftMargin: 3
                        }
                        radius: 2
                        color: card.swatchColor.length > 0
                            ? card.swatchColor
                            : (card.modelData.urgency === NotificationUrgency.Critical
                                ? Theme.danger
                                : (card.modelData.urgency === NotificationUrgency.Low ? Theme.textDim : Theme.accent))
                    }

                    MouseArea {
                        id: cardMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            card.modelData.dismiss();
                            root.removeToast(card.modelData);
                        }
                    }

                    ColumnLayout {
                        id: cardBody
                        anchors {
                            top: parent.top
                            left: parent.left
                            right: parent.right
                            topMargin: 10
                            leftMargin: 14
                            rightMargin: 12
                        }
                        spacing: 4

                        RowLayout {
                            Layout.fillWidth: true
                            Text {
                                text: card.modelData.appName || "Notification"
                                color: Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                Layout.fillWidth: true
                                elide: Text.ElideRight
                            }
                            Text {
                                text: "×"
                                color: Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                            }
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 10

                            Rectangle {
                                visible: card.swatchColor.length > 0
                                Layout.preferredWidth: 32
                                Layout.preferredHeight: 32
                                Layout.alignment: Qt.AlignVCenter
                                radius: Theme.radiusSm
                                color: card.swatchColor.length > 0 ? card.swatchColor : "transparent"
                                border.width: 1
                                border.color: Theme.borderActive
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 4

                                Text {
                                    visible: text.length > 0
                                    text: card.modelData.summary || ""
                                    color: Theme.text
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSize
                                    font.bold: true
                                    wrapMode: Text.Wrap
                                    Layout.fillWidth: true
                                }

                                Text {
                                    visible: text.length > 0
                                    text: card.modelData.body || ""
                                    color: Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSm
                                    wrapMode: Text.Wrap
                                    maximumLineCount: 4
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }
                        }

                        Row {
                            visible: card.modelData.actions && card.modelData.actions.length > 0
                            spacing: 6
                            Layout.topMargin: 4

                            Repeater {
                                model: card.modelData.actions
                                Rectangle {
                                    id: actBtn
                                    required property var modelData
                                    height: 22
                                    width: actLabel.implicitWidth + 14
                                    radius: Theme.radiusSm
                                    color: actMouse.containsMouse ? Theme.surfaceActive : Theme.surface
                                    border.width: 1
                                    border.color: Theme.border

                                    Text {
                                        id: actLabel
                                        anchors.centerIn: parent
                                        text: actBtn.modelData.text
                                        color: Theme.text
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontSizeSm
                                    }

                                    MouseArea {
                                        id: actMouse
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            actBtn.modelData.invoke();
                                            root.removeToast(card.modelData);
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
