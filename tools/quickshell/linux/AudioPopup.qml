import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire

PanelWindow {
    id: popup

    property bool open: false
    property int anchorRightMargin: 10

    visible: open

    anchors {
        top: true
        right: true
    }

    margins {
        top: Theme.barHeight + 6
        right: Math.max(10, anchorRightMargin)
    }

    implicitWidth: 440
    implicitHeight: Math.min(640, contentCol.implicitHeight + 28)
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-audio"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore

    HyprlandFocusGrab {
        active: popup.open
        windows: [popup]
        onCleared: popup.open = false
    }

    readonly property var defaultSink: Pipewire.defaultAudioSink
    readonly property var defaultSource: Pipewire.defaultAudioSource

    function isInternalNode(n) {
        if (!n || !n.properties) return false;
        const mc = n.properties["media.class"] || "";
        return mc.indexOf("/Internal") !== -1;
    }

    readonly property var outputDevices: {
        const all = Pipewire.nodes ? Pipewire.nodes.values : [];
        const list = [];
        for (let i = 0; i < all.length; i++) {
            const n = all[i];
            if (n && n.audio && n.isSink && !n.isStream && !isInternalNode(n)) list.push(n);
        }
        return list;
    }

    readonly property var inputDevices: {
        const all = Pipewire.nodes ? Pipewire.nodes.values : [];
        const list = [];
        for (let i = 0; i < all.length; i++) {
            const n = all[i];
            if (n && n.audio && !n.isSink && !n.isStream && !isInternalNode(n)) list.push(n);
        }
        return list;
    }

    readonly property var audioStreams: {
        const all = Pipewire.nodes ? Pipewire.nodes.values : [];
        const list = [];
        for (let i = 0; i < all.length; i++) {
            const n = all[i];
            if (n && n.audio && n.isSink && n.isStream) list.push(n);
        }
        return list;
    }

    readonly property var trackedNodes: {
        const list = [];
        if (defaultSink) list.push(defaultSink);
        if (defaultSource) list.push(defaultSource);
        if (popup.open) {
            for (let i = 0; i < outputDevices.length; i++) list.push(outputDevices[i]);
            for (let i = 0; i < inputDevices.length; i++) list.push(inputDevices[i]);
            for (let i = 0; i < audioStreams.length; i++) list.push(audioStreams[i]);
        }
        return list;
    }

    PwObjectTracker {
        objects: popup.trackedNodes
    }

    function nodePrimaryLabel(node) {
        if (!node) return "None";
        if (node.isStream && node.properties) {
            const appName = node.properties["application.name"] || node.properties["media.name"];
            if (appName && appName.length > 0) return appName;
        }
        if (node.nickname && node.nickname.length > 0) return node.nickname;
        if (node.description && node.description.length > 0) return node.description;
        return node.name || "Audio Device";
    }

    function nodeDetailLabel(node) {
        if (!node || node.isStream || !node.properties) return "";
        const prof = node.properties["device.profile.description"] || "";
        const primary = nodePrimaryLabel(node);
        if (prof.length > 0 && primary.toLowerCase().indexOf(prof.toLowerCase()) === -1) {
            return prof;
        }
        return "";
    }

    function nodeLabel(node) {
        const primary = nodePrimaryLabel(node);
        const detail = nodeDetailLabel(node);
        return detail.length > 0 ? `${primary} · ${detail}` : primary;
    }

    component VolumeSlider: Item {
        id: slider
        property real value: 0
        property bool muted: false
        signal valueEdited(real nextValue)

        implicitHeight: 18
        Layout.fillWidth: true

        function updateFromX(xPos) {
            const ratio = Math.max(0, Math.min(1, xPos / Math.max(1, width)));
            slider.valueEdited(Math.round(ratio * 100) / 100);
        }

        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            anchors.left: parent.left
            anchors.right: parent.right
            height: 5
            radius: 3
            color: Theme.border

            Rectangle {
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: parent.width * Math.max(0, Math.min(1, slider.value))
                radius: 3
                color: slider.muted ? Theme.danger : Theme.accent
            }
        }

        Rectangle {
            width: 12
            height: 12
            radius: 6
            anchors.verticalCenter: parent.verticalCenter
            x: Math.max(0, Math.min(parent.width - width, parent.width * Math.max(0, Math.min(1, slider.value)) - width / 2))
            color: slider.muted ? Theme.danger : Theme.accent
        }

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onPressed: mouse => slider.updateFromX(mouse.x)
            onPositionChanged: mouse => {
                if (pressed) slider.updateFromX(mouse.x);
            }
            onWheel: wheel => {
                const delta = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                slider.valueEdited(Math.max(0, Math.min(1, Math.round((slider.value + delta) * 100) / 100)));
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
                    text: "AUDIO"
                    color: Theme.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    font.bold: true
                }
                Item { Layout.fillWidth: true }
                Rectangle {
                    visible: popup.defaultSink && popup.defaultSink.audio
                    Layout.preferredWidth: muteToggleText.implicitWidth + 16
                    Layout.preferredHeight: 28
                    radius: Theme.radiusSm
                    color: (popup.defaultSink && popup.defaultSink.audio && popup.defaultSink.audio.muted)
                        ? Theme.danger
                        : Theme.surface
                    border.width: 1
                    border.color: (popup.defaultSink && popup.defaultSink.audio && popup.defaultSink.audio.muted)
                        ? Theme.danger
                        : Theme.border

                    Text {
                        id: muteToggleText
                        anchors.centerIn: parent
                        text: (popup.defaultSink && popup.defaultSink.audio && popup.defaultSink.audio.muted) ? "Muted" : "Mute"
                        color: (popup.defaultSink && popup.defaultSink.audio && popup.defaultSink.audio.muted)
                            ? Theme.accentText
                            : Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                        font.bold: popup.defaultSink && popup.defaultSink.audio && popup.defaultSink.audio.muted
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (popup.defaultSink && popup.defaultSink.audio) {
                                popup.defaultSink.audio.muted = !popup.defaultSink.audio.muted;
                            }
                        }
                    }
                }
            }

            // Master output card
            Rectangle {
                Layout.fillWidth: true
                visible: popup.defaultSink && popup.defaultSink.audio
                implicitHeight: outCardCol.implicitHeight + 16
                radius: Theme.radiusSm
                color: Theme.surface
                border.width: 1
                border.color: (popup.defaultSink && popup.defaultSink.audio && popup.defaultSink.audio.muted)
                    ? Theme.danger
                    : Theme.border

                ColumnLayout {
                    id: outCardCol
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
                            readonly property bool isMuted: popup.defaultSink && popup.defaultSink.audio ? popup.defaultSink.audio.muted : true
                            readonly property real vol: popup.defaultSink && popup.defaultSink.audio ? (popup.defaultSink.audio.volume || 0) : 0
                            text: isMuted ? "󰖁" : (vol > 0.5 ? "󰕾" : "󰖀")
                            color: isMuted ? Theme.danger : Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: 14
                        }
                        Text {
                            text: popup.nodeLabel(popup.defaultSink)
                            color: Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Text {
                            readonly property bool isMuted: popup.defaultSink && popup.defaultSink.audio ? popup.defaultSink.audio.muted : true
                            readonly property int pct: popup.defaultSink && popup.defaultSink.audio ? Math.round((popup.defaultSink.audio.volume || 0) * 100) : 0
                            text: isMuted ? "MUTE" : `${pct}%`
                            color: isMuted ? Theme.danger : Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                            font.bold: true
                        }
                    }

                    VolumeSlider {
                        value: popup.defaultSink && popup.defaultSink.audio ? (popup.defaultSink.audio.volume || 0) : 0
                        muted: popup.defaultSink && popup.defaultSink.audio ? popup.defaultSink.audio.muted : false
                        onValueEdited: nextValue => {
                            if (popup.defaultSink && popup.defaultSink.audio) {
                                popup.defaultSink.audio.muted = false;
                                popup.defaultSink.audio.volume = nextValue;
                            }
                        }
                    }
                }
            }

            // Output device switcher
            ColumnLayout {
                Layout.fillWidth: true
                visible: popup.outputDevices.length > 1
                spacing: 4

                Text {
                    text: "OUTPUT DEVICES"
                    color: Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                }

                Repeater {
                    model: popup.outputDevices
                    Rectangle {
                        required property var modelData
                        readonly property bool isActive: popup.defaultSink && popup.defaultSink.id === modelData.id
                        Layout.fillWidth: true
                        height: 34
                        radius: Theme.radiusSm
                        color: outDevMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                        border.width: 1
                        border.color: isActive ? Theme.ok : Theme.border

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 6

                            Text {
                                text: isActive ? "●" : "○"
                                color: isActive ? Theme.ok : Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSm
                            }

                            Text {
                                text: popup.nodePrimaryLabel(modelData)
                                color: isActive ? Theme.text : Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSm
                                font.bold: isActive
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                visible: text.length > 0
                                text: popup.nodeDetailLabel(modelData)
                                color: Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                Layout.maximumWidth: 190
                            }
                        }

                        MouseArea {
                            id: outDevMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Pipewire.preferredDefaultAudioSink = modelData
                        }
                    }
                }
            }

            // Input (Microphone) card
            Rectangle {
                Layout.fillWidth: true
                visible: popup.defaultSource && popup.defaultSource.audio
                implicitHeight: inCardCol.implicitHeight + 16
                radius: Theme.radiusSm
                color: Theme.surface
                border.width: 1
                border.color: (popup.defaultSource && popup.defaultSource.audio && popup.defaultSource.audio.muted)
                    ? Theme.danger
                    : Theme.border

                ColumnLayout {
                    id: inCardCol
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
                            readonly property bool isMuted: popup.defaultSource && popup.defaultSource.audio ? popup.defaultSource.audio.muted : true
                            text: isMuted ? "󰍭" : "󰍬"
                            color: isMuted ? Theme.danger : Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: 14

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (popup.defaultSource && popup.defaultSource.audio) {
                                        popup.defaultSource.audio.muted = !popup.defaultSource.audio.muted;
                                    }
                                }
                            }
                        }
                        Text {
                            text: popup.nodeLabel(popup.defaultSource)
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                        Text {
                            readonly property bool isMuted: popup.defaultSource && popup.defaultSource.audio ? popup.defaultSource.audio.muted : true
                            readonly property int pct: popup.defaultSource && popup.defaultSource.audio ? Math.round((popup.defaultSource.audio.volume || 0) * 100) : 0
                            text: isMuted ? "MUTE" : `${pct}%`
                            color: isMuted ? Theme.danger : Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                        }
                    }

                    VolumeSlider {
                        value: popup.defaultSource && popup.defaultSource.audio ? (popup.defaultSource.audio.volume || 0) : 0
                        muted: popup.defaultSource && popup.defaultSource.audio ? popup.defaultSource.audio.muted : false
                        onValueEdited: nextValue => {
                            if (popup.defaultSource && popup.defaultSource.audio) {
                                popup.defaultSource.audio.muted = false;
                                popup.defaultSource.audio.volume = nextValue;
                            }
                        }
                    }
                }
            }

            // Input device switcher (when multiple microphones exist)
            ColumnLayout {
                Layout.fillWidth: true
                visible: popup.inputDevices.length > 1
                spacing: 4

                Text {
                    text: "INPUT DEVICES"
                    color: Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                }

                Repeater {
                    model: popup.inputDevices
                    Rectangle {
                        required property var modelData
                        readonly property bool isActive: popup.defaultSource && popup.defaultSource.id === modelData.id
                        Layout.fillWidth: true
                        height: 32
                        radius: Theme.radiusSm
                        color: inDevMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                        border.width: 1
                        border.color: isActive ? Theme.ok : Theme.border

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            spacing: 6

                            Text {
                                text: isActive ? "●" : "○"
                                color: isActive ? Theme.ok : Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSm
                            }

                            Text {
                                text: popup.nodePrimaryLabel(modelData)
                                color: isActive ? Theme.text : Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSm
                                font.bold: isActive
                                elide: Text.ElideRight
                                Layout.fillWidth: true
                            }

                            Text {
                                visible: text.length > 0
                                text: popup.nodeDetailLabel(modelData)
                                color: Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: 11
                                elide: Text.ElideRight
                                Layout.maximumWidth: 190
                            }
                        }

                        MouseArea {
                            id: inDevMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: Pipewire.preferredDefaultAudioSource = modelData
                        }
                    }
                }
            }

            // Active application streams
            ColumnLayout {
                Layout.fillWidth: true
                visible: popup.audioStreams.length > 0
                spacing: 4

                Text {
                    text: "APPLICATIONS"
                    color: Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                }

                Repeater {
                    model: popup.audioStreams
                    Rectangle {
                        required property var modelData
                        Layout.fillWidth: true
                        implicitHeight: streamCol.implicitHeight + 12
                        radius: Theme.radiusSm
                        color: Theme.surface
                        border.width: 1
                        border.color: Theme.border

                        ColumnLayout {
                            id: streamCol
                            anchors {
                                top: parent.top
                                left: parent.left
                                right: parent.right
                                margins: 6
                            }
                            spacing: 4

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6
                                Text {
                                    readonly property bool isMuted: modelData.audio ? modelData.audio.muted : false
                                    text: isMuted ? "󰖁" : "󰎈"
                                    color: isMuted ? Theme.danger : Theme.textMuted
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 13

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (modelData.audio) modelData.audio.muted = !modelData.audio.muted;
                                        }
                                    }
                                }
                                Text {
                                    text: popup.nodeLabel(modelData)
                                    color: Theme.text
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSm
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Text {
                                    readonly property bool isMuted: modelData.audio ? modelData.audio.muted : false
                                    readonly property int pct: modelData.audio ? Math.round((modelData.audio.volume || 0) * 100) : 0
                                    text: isMuted ? "MUTE" : `${pct}%`
                                    color: isMuted ? Theme.danger : Theme.textDim
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.fontSizeSm
                                }
                            }

                            VolumeSlider {
                                value: modelData.audio ? (modelData.audio.volume || 0) : 0
                                muted: modelData.audio ? modelData.audio.muted : false
                                onValueEdited: nextValue => {
                                    if (modelData.audio) {
                                        modelData.audio.muted = false;
                                        modelData.audio.volume = nextValue;
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // Footer (Advanced TUI button)
            RowLayout {
                Layout.fillWidth: true
                Rectangle {
                    Layout.preferredWidth: wiremixLabel.implicitWidth + 16
                    Layout.preferredHeight: 28
                    radius: Theme.radiusSm
                    color: wiremixMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.width: 1
                    border.color: Theme.border
                    Text {
                        id: wiremixLabel
                        anchors.centerIn: parent
                        text: "wiremix"
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                    }
                    MouseArea {
                        id: wiremixMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            popup.open = false;
                            Quickshell.execDetached(["ghostty", "--class=com.pinaka.tui", "-e", "wiremix"]);
                        }
                    }
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: `${popup.outputDevices.length} out · ${popup.audioStreams.length} app${popup.audioStreams.length === 1 ? "" : "s"}`
                    color: Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSm
                }
            }
        }
    }
}
