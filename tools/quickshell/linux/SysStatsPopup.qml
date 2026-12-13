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
    required property SysStats stats
    readonly property var details: stats.snapshot
    readonly property var gpu: stats.gpu
    readonly property bool hasVram: gpu[3] > 0 && Number.isFinite(gpu[2])

    onOpenChanged: stats.detailed = open
    visible: open

    anchors {
        top: true
        right: true
    }

    margins {
        top: Theme.barHeight + 6
        right: Theme.snapEven(Math.max(10, anchorRightMargin))
    }

    implicitWidth: 420
    implicitHeight: Math.min(580, Theme.snapEven(contentCol.implicitHeight + 28))
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-stats"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore

    HyprlandFocusGrab {
        active: popup.open
        windows: [popup]
        onCleared: popup.open = false
    }

    component MetricRow: ColumnLayout {
        id: metric
        property string label: ""
        property string valueText: ""
        property int percent: 0
        property color barColor: percent >= 85 ? Theme.danger : (percent >= 65 ? Theme.warn : Theme.accent)

        Layout.fillWidth: true
        spacing: 4

        RowLayout {
            Layout.fillWidth: true
            Text {
                text: metric.label
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontSizeSm
            }
            Item { Layout.fillWidth: true }
            Text {
                text: metric.valueText
                color: Theme.text
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSizeSm
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 5
            radius: 3
            color: Theme.border
            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: parent.width * Math.max(0, Math.min(1, metric.percent / 100))
                radius: 3
                color: metric.barColor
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
                Text {
                    text: "SYSTEM"
                    color: Theme.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    font.bold: true
                }
                Item { Layout.fillWidth: true }
                Text {
                    visible: !!popup.details.uptime
                    text: `up ${popup.details.uptime || ""}`
                    color: Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSm
                }
            }

            // Metrics card
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: metricsCol.implicitHeight + 16
                radius: Theme.radiusSm
                color: Theme.surface
                border.width: 1
                border.color: Theme.border

                ColumnLayout {
                    id: metricsCol
                    anchors {
                        top: parent.top
                        left: parent.left
                        right: parent.right
                        margins: 8
                    }
                    spacing: 8

                    MetricRow {
                        label: popup.details.temp ? `CPU (${popup.details.temp})` : "CPU"
                        percent: popup.stats.cpuPercent
                        valueText: `${percent}%`
                    }

                    MetricRow {
                        label: "Memory"
                        percent: popup.stats.memPercent
                        valueText: popup.details.memory ? `${popup.details.memory} (${percent}%)` : `${percent}%`
                    }

                    MetricRow {
                        visible: !!popup.details.swap
                        label: "Swap"
                        percent: popup.details.swapPct || 0
                        valueText: `${popup.details.swap || ""} (${percent}%)`
                    }

                    MetricRow {
                        visible: popup.stats.hasGpu
                        label: Number.isFinite(popup.gpu[4])
                            ? `GPU (${popup.stats.gpuTemp}°C · ${Math.round(popup.gpu[4])}W)`
                            : `GPU (${popup.stats.gpuTemp}°C)`
                        percent: popup.stats.gpuPercent
                        valueText: `${percent}%`
                    }

                    MetricRow {
                        visible: popup.hasVram
                        label: "VRAM"
                        percent: popup.hasVram ? Math.round(100 * popup.gpu[2] / popup.gpu[3]) : 0
                        valueText: popup.hasVram
                            ? `${(popup.gpu[2] / 1024).toFixed(1)} / ${(popup.gpu[3] / 1024).toFixed(1)} GiB (${percent}%)`
                            : ""
                    }
                }
            }

            // Top processes
            ColumnLayout {
                Layout.fillWidth: true
                visible: (popup.details.processes?.length || 0) > 0
                spacing: 4

                RowLayout {
                    Layout.fillWidth: true
                    Text {
                        text: "TOP PROCESSES"
                        color: Theme.textDim
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                        font.bold: true
                    }
                    Item { Layout.fillWidth: true }
                    Text {
                        visible: !!popup.details.load
                        text: `load ${popup.details.load || ""}`
                        color: Theme.textDim
                        font.family: Theme.fontFamily
                        font.pixelSize: 11
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: procCol.implicitHeight + 12
                    radius: Theme.radiusSm
                    color: Theme.surface
                    border.width: 1
                    border.color: Theme.border

                    ColumnLayout {
                        id: procCol
                        anchors {
                            top: parent.top
                            left: parent.left
                            right: parent.right
                            margins: 6
                        }
                        spacing: 3

                        // Column headers
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 8
                            Text {
                                text: "PROCESS"
                                color: Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                                Layout.fillWidth: true
                            }
                            Text {
                                text: "CPU"
                                color: Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                                Layout.preferredWidth: 56
                                horizontalAlignment: Text.AlignRight
                            }
                            Text {
                                text: "MEM"
                                color: Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                font.bold: true
                                Layout.preferredWidth: 52
                                horizontalAlignment: Text.AlignRight
                            }
                        }

                        Rectangle {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 1
                            color: Theme.border
                        }

                        Repeater {
                            model: popup.details.processes || []
                            RowLayout {
                                id: processRow
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: 8
                                Text {
                                    text: processRow.modelData.name
                                    textFormat: Text.PlainText
                                    color: Theme.text
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSm
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Text {
                                    text: processRow.modelData.cpu
                                    color: Theme.textMuted
                                    font.family: Theme.fontMono
                                    font.pixelSize: Theme.fontSizeSm
                                    Layout.preferredWidth: 56
                                    horizontalAlignment: Text.AlignRight
                                }
                                Text {
                                    text: processRow.modelData.mem
                                    color: Theme.textDim
                                    font.family: Theme.fontMono
                                    font.pixelSize: Theme.fontSizeSm
                                    Layout.preferredWidth: 52
                                    horizontalAlignment: Text.AlignRight
                                }
                            }
                        }
                    }
                }
            }

            // Footer (System Monitor button)
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Rectangle {
                    Layout.preferredWidth: monitorLabel.implicitWidth + 16
                    Layout.preferredHeight: 28
                    radius: Theme.radiusSm
                    color: monitorMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.width: 1
                    border.color: Theme.border
                    Text {
                        id: monitorLabel
                        anchors.centerIn: parent
                        text: "Resources"
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                    }
                    MouseArea {
                        id: monitorMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            popup.open = false;
                            Quickshell.execDetached(["resources"]);
                        }
                    }
                }

                Item { Layout.fillWidth: true }
            }
        }
    }
}
