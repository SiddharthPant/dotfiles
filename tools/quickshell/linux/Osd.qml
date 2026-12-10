import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Pipewire

Item {
    id: root
    visible: false

    property bool osdVisible: false
    property bool initialized: false
    property real lastVolume: -1
    property bool lastMuted: false

    PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }

    readonly property var sink: Pipewire.defaultAudioSink
    readonly property real currentVolume: sink && sink.audio ? (sink.audio.volume || 0) : 0
    readonly property bool currentMuted: sink && sink.audio ? sink.audio.muted : false

    function triggerOsd() {
        if (!initialized) return;
        osdVisible = true;
        hideTimer.restart();
    }

    onCurrentVolumeChanged: {
        if (!initialized) {
            lastVolume = currentVolume;
            return;
        }
        if (Math.abs(currentVolume - lastVolume) > 0.001) {
            lastVolume = currentVolume;
            triggerOsd();
        }
    }

    onCurrentMutedChanged: {
        if (!initialized) {
            lastMuted = currentMuted;
            return;
        }
        if (currentMuted !== lastMuted) {
            lastMuted = currentMuted;
            triggerOsd();
        }
    }

    // Ignore initial PipeWire hydration during startup
    Timer {
        interval: 800
        running: true
        onTriggered: {
            root.lastVolume = root.currentVolume;
            root.lastMuted = root.currentMuted;
            root.initialized = true;
        }
    }

    Timer {
        id: hideTimer
        interval: 1500
        onTriggered: root.osdVisible = false
    }

    PanelWindow {
        visible: root.osdVisible

        anchors {
            bottom: true
        }

        margins {
            bottom: 48
        }

        implicitWidth: 232
        implicitHeight: 42
        color: "transparent"

        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-osd"
        exclusionMode: ExclusionMode.Ignore

        Rectangle {
            anchors.fill: parent
            radius: Theme.radius
            color: Theme.bg
            border.width: 1
            border.color: root.currentMuted ? Theme.danger : Theme.borderActive

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 14
                anchors.rightMargin: 14
                spacing: 10

                Text {
                    text: root.currentMuted ? "󰖁" : (root.currentVolume > 0.5 ? "󰕾" : "󰖀")
                    color: root.currentMuted ? Theme.danger : Theme.text
                    font.family: Theme.fontFamily
                    font.pixelSize: 15
                }

                Rectangle {
                    Layout.fillWidth: true
                    height: 6
                    radius: 3
                    color: Theme.surfaceHover

                    Rectangle {
                        width: parent.width * Math.max(0, Math.min(1, root.currentVolume))
                        height: parent.height
                        radius: 3
                        color: root.currentMuted ? Theme.danger : Theme.accent
                    }
                }

                Text {
                    text: root.currentMuted ? "MUTE" : `${Math.round(root.currentVolume * 100)}%`
                    color: root.currentMuted ? Theme.danger : Theme.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSm
                    Layout.preferredWidth: 36
                    horizontalAlignment: Text.AlignRight
                }
            }
        }
    }
}
