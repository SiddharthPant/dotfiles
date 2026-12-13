import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris

PanelWindow {
    id: popup

    property bool open: false
    property int anchorRightMargin: 10
    property bool scrollToMediaOnOpen: false
    property string selectedDbusName: ""
    property real displayPosition: 0

    visible: open

    anchors {
        top: true
        right: true
    }

    margins {
        top: Theme.barHeight + 6
        right: Theme.snapEven(Math.max(10, anchorRightMargin))
    }

    implicitWidth: 440
    readonly property int naturalHeight: headerRow.implicitHeight + bodyCol.implicitHeight + footerRow.implicitHeight + 52
    implicitHeight: Math.min(760, Theme.snapEven(naturalHeight))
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

    // --- PipeWire audio state ---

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

    // --- MPRIS media state ---

    readonly property var controllablePlayers: {
        const raw = Mpris.players ? Mpris.players.values : [];
        const list = [];
        for (let i = 0; i < raw.length; i++) {
            if (raw[i] && raw[i].canControl) list.push(raw[i]);
        }
        return list;
    }

    readonly property var activePlayer: {
        const list = controllablePlayers;
        if (list.length === 0) return null;
        if (selectedDbusName.length > 0) {
            for (let i = 0; i < list.length; i++) {
                if (list[i].dbusName === selectedDbusName) return list[i];
            }
        }
        for (let i = 0; i < list.length; i++) {
            if (list[i].isPlaying) return list[i];
        }
        return list[0];
    }

    readonly property int activePlayerIndex: {
        const list = controllablePlayers;
        if (!activePlayer) return -1;
        for (let i = 0; i < list.length; i++) {
            if (list[i].dbusName === activePlayer.dbusName) return i;
        }
        return 0;
    }

    function cleanToken(s) {
        return (s || "").toLowerCase().replace(/[^a-z0-9]+/g, "");
    }

    function playerShortName(player) {
        if (!player) return "Media";
        const raw = (player.identity || player.desktopEntry || "Media").replace(/^Mozilla\s+/i, "").trim();
        if (raw.length === 0) return "Media";
        return raw.charAt(0).toUpperCase() + raw.slice(1);
    }

    function playerMatchesStream(player, node) {
        if (!player || !node || !node.properties) return false;
        const pKeys = [
            cleanToken(player.desktopEntry),
            cleanToken(player.identity),
            cleanToken((player.dbusName || "").replace(/^org\.mpris\.MediaPlayer2\./, "").split(".")[0])
        ].filter(k => k.length > 0);

        const nKeys = [
            cleanToken(node.properties["application.name"]),
            cleanToken(node.properties["application.process.binary"]),
            cleanToken(node.name)
        ].filter(k => k.length > 0);

        for (let i = 0; i < pKeys.length; i++) {
            for (let j = 0; j < nKeys.length; j++) {
                if (pKeys[i] === nKeys[j] || pKeys[i].indexOf(nKeys[j]) !== -1 || nKeys[j].indexOf(pKeys[i]) !== -1) {
                    return true;
                }
            }
        }
        return false;
    }

    function streamMatchesTrack(player, node) {
        if (!player || !node || !node.properties) return false;
        const track = (player.trackTitle || "").trim().toLowerCase();
        const media = (node.properties["media.name"] || "").trim().toLowerCase();
        if (track.length === 0 || media.length === 0) return false;
        return media === track || media.indexOf(track) !== -1 || track.indexOf(media) !== -1;
    }

    readonly property var activePlayerStreams: {
        if (!activePlayer) return [];
        const matched = [];
        for (let i = 0; i < audioStreams.length; i++) {
            const n = audioStreams[i];
            if (playerMatchesStream(activePlayer, n)) matched.push(n);
        }
        matched.sort((a, b) => {
            const am = streamMatchesTrack(activePlayer, a) ? 1 : 0;
            const bm = streamMatchesTrack(activePlayer, b) ? 1 : 0;
            return bm - am;
        });
        return matched;
    }

    function cyclePlayer(delta) {
        const list = controllablePlayers;
        if (list.length <= 1) return;
        const cur = Math.max(0, activePlayerIndex);
        const next = (cur + delta + list.length) % list.length;
        selectedDbusName = list[next].dbusName;
    }

    function focusPlayer(player) {
        if (!player) return;
        const clean = s => (s || "").replace(/[\u0000-\u001f]/g, " ").trim().toLowerCase();
        const desktop = clean(player.desktopEntry);
        const identity = clean(player.identity);
        const dbusShort = clean(
            (player.dbusName || "")
                .replace(/^org\.mpris\.MediaPlayer2\./, "")
                .split(".")[0]
        );
        const track = clean(player.trackTitle);

        if (player.canRaise) {
            player.raise();
        }
        popup.open = false;

        const lua =
            "local keys = {" +
            JSON.stringify(desktop) + "," +
            JSON.stringify(dbusShort) + "," +
            JSON.stringify(identity) +
            "}; local track = " + JSON.stringify(track) + "; " +
            "local best, bestScore = nil, 0; " +
            "for _, w in ipairs(hl.get_windows() or {}) do " +
            "  local cls = (w.class or ''):lower(); " +
            "  local icls = (w.initial_class or ''):lower(); " +
            "  local wt = (w.title or ''):lower(); " +
            "  local s = 0; " +
            "  for _, k in ipairs(keys) do " +
            "    if k ~= '' then " +
            "      if cls == k or icls == k then s = math.max(s, 4) " +
            "      elseif cls:find(k, 1, true) or icls:find(k, 1, true) then s = math.max(s, 3) " +
            "      elseif wt:find(k, 1, true) then s = math.max(s, 1) end " +
            "    end " +
            "  end; " +
            "  if s > 0 and track ~= '' and wt:find(track, 1, true) then s = s + 2 end; " +
            "  if s > bestScore then best, bestScore = w, s end " +
            "end; " +
            "if best then hl.dispatch(hl.dsp.focus({ window = 'address:' .. best.address })) end";

        Quickshell.execDetached(["hyprctl", "eval", lua]);
    }

    function formatTime(secs) {
        const s = Math.max(0, Math.floor(secs || 0));
        const h = Math.floor(s / 3600);
        const m = Math.floor((s % 3600) / 60);
        const r = s % 60;
        const pad = n => (n < 10 ? "0" + n : "" + n);
        return h > 0 ? `${h}:${pad(m)}:${pad(r)}` : `${m}:${pad(r)}`;
    }

    function syncPosition() {
        if (activePlayer && activePlayer.positionSupported) {
            displayPosition = activePlayer.position || 0;
        } else {
            displayPosition = 0;
        }
    }

    onActivePlayerChanged: {
        syncPosition();
        mediaStreamsFlick.contentY = 0;
    }
    onOpenChanged: {
        if (open) {
            syncPosition();
            if (scrollToMediaOnOpen && activePlayer) {
                Qt.callLater(() => {
                    bodyFlick.contentY = Math.max(0, bodyFlick.contentHeight - bodyFlick.height);
                });
            } else {
                bodyFlick.contentY = 0;
            }
            scrollToMediaOnOpen = false;
        }
    }

    Connections {
        target: popup.activePlayer
        function onPositionChanged() { popup.syncPosition(); }
        function onTrackChanged() { popup.syncPosition(); }
    }

    Timer {
        interval: 1000
        running: popup.visible && popup.activePlayer && popup.activePlayer.isPlaying && popup.activePlayer.positionSupported
        repeat: true
        onTriggered: popup.syncPosition()
    }

    // --- Label helpers ---

    function singleLine(s) {
        return (s || "").replace(/\s+/g, " ").trim();
    }

    function nodePrimaryLabel(node) {
        if (!node) return "None";
        if (node.isStream && node.properties) {
            const appName = singleLine(node.properties["application.name"] || node.properties["media.name"]);
            if (appName.length > 0) return appName;
        }
        const nick = singleLine(node.nickname);
        if (nick.length > 0) return nick;
        const desc = singleLine(node.description);
        if (desc.length > 0) return desc;
        return singleLine(node.name) || "Audio Device";
    }

    function nodeDetailLabel(node) {
        if (!node || !node.properties) return "";
        if (node.isStream) {
            const appName = singleLine(node.properties["application.name"]);
            const mediaName = singleLine(node.properties["media.name"]);
            if (mediaName.length > 0 && mediaName.toLowerCase() !== appName.toLowerCase()) {
                return mediaName;
            }
            return "";
        }
        const prof = singleLine(node.properties["device.profile.description"]);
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

    // --- Reusable components ---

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

    // --- Popup container ---

    Rectangle {
        anchors.fill: parent
        color: Theme.bg
        border.width: 1
        border.color: Theme.borderActive
        radius: Theme.radius

        Keys.onEscapePressed: popup.open = false

        ColumnLayout {
            id: rootCol
            anchors.fill: parent
            anchors.margins: 14
            spacing: 12

            // Header (pinned)
            RowLayout {
                id: headerRow
                Layout.fillWidth: true
                Text {
                    text: popup.activePlayer ? "AUDIO & MEDIA" : "AUDIO"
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

            // Scrollable body
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Flickable {
                    id: bodyFlick
                    anchors.fill: parent
                    clip: true
                    contentWidth: width
                    contentHeight: bodyCol.implicitHeight
                    flickableDirection: Flickable.VerticalFlick
                    boundsBehavior: Flickable.StopAtBounds
                    interactive: contentHeight > height

                    ColumnLayout {
                        id: bodyCol
                        width: bodyFlick.width - (bodyFlick.contentHeight > bodyFlick.height + 1 ? 8 : 0)
                        spacing: 12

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
                                        textFormat: Text.PlainText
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
                                            textFormat: Text.PlainText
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
                                            textFormat: Text.PlainText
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
                                        textFormat: Text.PlainText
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

                        // Input device switcher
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
                                            textFormat: Text.PlainText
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
                                            textFormat: Text.PlainText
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

                        // Fallback application streams when no MPRIS media player is active
                        ColumnLayout {
                            Layout.fillWidth: true
                            visible: popup.activePlayer === null && popup.audioStreams.length > 0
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
                                    id: otherCard
                                    required property var modelData
                                    readonly property string primaryText: popup.nodePrimaryLabel(modelData)
                                    readonly property string detailText: popup.nodeDetailLabel(modelData)
                                    readonly property bool isMuted: (modelData && modelData.audio) ? modelData.audio.muted : false
                                    readonly property real vol: (modelData && modelData.audio) ? (modelData.audio.volume || 0) : 0

                                    Layout.fillWidth: true
                                    implicitHeight: otherStreamCol.implicitHeight + 12
                                    radius: Theme.radiusSm
                                    color: Theme.surface
                                    border.width: 1
                                    border.color: isMuted ? Theme.danger : Theme.border

                                    ColumnLayout {
                                        id: otherStreamCol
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
                                                text: otherCard.isMuted ? "󰖁" : "󰎈"
                                                color: otherCard.isMuted ? Theme.danger : Theme.textMuted
                                                font.family: Theme.fontFamily
                                                font.pixelSize: 13

                                                MouseArea {
                                                    anchors.fill: parent
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: {
                                                        if (otherCard.modelData && otherCard.modelData.audio) {
                                                            otherCard.modelData.audio.muted = !otherCard.modelData.audio.muted;
                                                        }
                                                    }
                                                }
                                            }
                                            Text {
                                                text: otherCard.primaryText
                                                textFormat: Text.PlainText
                                                color: Theme.text
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Theme.fontSizeSm
                                                font.bold: otherCard.detailText.length > 0
                                                maximumLineCount: 1
                                                elide: Text.ElideRight
                                                Layout.fillWidth: otherCard.detailText.length === 0
                                                Layout.maximumWidth: otherCard.detailText.length > 0 ? 140 : Number.POSITIVE_INFINITY
                                            }
                                            Text {
                                                visible: otherCard.detailText.length > 0
                                                text: `· ${otherCard.detailText}`
                                                textFormat: Text.PlainText
                                                color: Theme.textMuted
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Theme.fontSizeSm
                                                maximumLineCount: 1
                                                elide: Text.ElideRight
                                                Layout.fillWidth: true
                                            }
                                            Text {
                                                readonly property int pct: Math.round(otherCard.vol * 100)
                                                text: otherCard.isMuted ? "MUTE" : `${pct}%`
                                                color: otherCard.isMuted ? Theme.danger : Theme.textDim
                                                font.family: Theme.fontFamily
                                                font.pixelSize: Theme.fontSizeSm
                                            }
                                        }

                                        VolumeSlider {
                                            value: otherCard.vol
                                            muted: otherCard.isMuted
                                            onValueEdited: nextValue => {
                                                if (otherCard.modelData && otherCard.modelData.audio) {
                                                    otherCard.modelData.audio.muted = false;
                                                    otherCard.modelData.audio.volume = nextValue;
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Media controls + contextual scrollable volume sliders for the selected player
                        ColumnLayout {
                            Layout.fillWidth: true
                            visible: popup.activePlayer !== null
                            spacing: 6

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 6

                                Text {
                                    text: "MEDIA"
                                    color: Theme.textDim
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 11
                                    font.bold: true
                                }

                                Item { Layout.fillWidth: true }

                                // Compact ‹ 1/N › pager when multiple players exist
                                RowLayout {
                                    visible: popup.controllablePlayers.length > 1
                                    spacing: 4

                                    Rectangle {
                                        Layout.preferredWidth: 22
                                        Layout.preferredHeight: 22
                                        radius: Theme.radiusSm
                                        color: prevPlayerMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                                        border.width: 1
                                        border.color: Theme.border

                                        Text {
                                            anchors.centerIn: parent
                                            text: "‹"
                                            color: Theme.text
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 13
                                        }

                                        MouseArea {
                                            id: prevPlayerMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: popup.cyclePlayer(-1)
                                        }
                                    }

                                    Text {
                                        text: `${Math.max(1, popup.activePlayerIndex + 1)}/${popup.controllablePlayers.length}`
                                        color: Theme.textDim
                                        font.family: Theme.fontMono
                                        font.pixelSize: 11
                                    }

                                    Rectangle {
                                        Layout.preferredWidth: 22
                                        Layout.preferredHeight: 22
                                        radius: Theme.radiusSm
                                        color: nextPlayerMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                                        border.width: 1
                                        border.color: Theme.border

                                        Text {
                                            anchors.centerIn: parent
                                            text: "›"
                                            color: Theme.text
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 13
                                        }

                                        MouseArea {
                                            id: nextPlayerMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: popup.cyclePlayer(1)
                                        }
                                    }
                                }
                            }

                            // Horizontal player selector chips
                            Flickable {
                                visible: popup.controllablePlayers.length > 1
                                Layout.fillWidth: true
                                Layout.preferredHeight: 28
                                contentWidth: playerChipRow.implicitWidth
                                contentHeight: 28
                                clip: true
                                boundsBehavior: Flickable.StopAtBounds

                                Row {
                                    id: playerChipRow
                                    spacing: 6
                                    height: 28

                                    Repeater {
                                        model: popup.controllablePlayers
                                        Rectangle {
                                            required property var modelData
                                            readonly property bool selected: popup.activePlayer && popup.activePlayer.dbusName === modelData.dbusName
                                            height: 26
                                            width: chipRow.implicitWidth + 16
                                            radius: Theme.radiusSm
                                            color: selected
                                                ? Theme.surfaceActive
                                                : (chipMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                                            border.width: 1
                                            border.color: selected ? Theme.borderActive : Theme.border

                                            Row {
                                                id: chipRow
                                                anchors.centerIn: parent
                                                spacing: 5

                                                Text {
                                                    text: modelData.isPlaying ? "󰏤" : "󰐊"
                                                    color: modelData.isPlaying ? Theme.ok : Theme.textDim
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 12
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }

                                                Text {
                                                    textFormat: Text.PlainText
                                                    text: popup.playerShortName(modelData)
                                                    color: selected ? Theme.text : Theme.textMuted
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: Theme.fontSizeSm
                                                    font.bold: selected
                                                    anchors.verticalCenter: parent.verticalCenter
                                                }
                                            }

                                            MouseArea {
                                                id: chipMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: popup.selectedDbusName = modelData.dbusName
                                            }
                                        }
                                    }
                                }
                            }

                            // Unified media player card
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: mediaCardCol.implicitHeight + 20
                                radius: Theme.radiusSm
                                color: Theme.surface
                                border.width: 1
                                border.color: Theme.border

                                ColumnLayout {
                                    id: mediaCardCol
                                    anchors {
                                        top: parent.top
                                        left: parent.left
                                        right: parent.right
                                        margins: 10
                                    }
                                    spacing: 10

                                    // Now playing (artwork + metadata; click to focus player window)
                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: 78
                                        radius: Theme.radiusSm
                                        color: nowPlayingMouse.containsMouse ? Theme.surfaceHover : Theme.bg
                                        border.width: 1
                                        border.color: nowPlayingMouse.containsMouse ? Theme.borderActive : Theme.border
                                        clip: true

                                        MouseArea {
                                            id: nowPlayingMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: popup.focusPlayer(popup.activePlayer)
                                        }

                                        RowLayout {
                                            anchors.fill: parent
                                            anchors.margins: 8
                                            spacing: 10

                                            Rectangle {
                                                Layout.preferredWidth: 62
                                                Layout.preferredHeight: 62
                                                radius: Theme.radiusSm
                                                color: Theme.surface
                                                border.width: 1
                                                border.color: Theme.border
                                                clip: true

                                                Image {
                                                    id: artImg
                                                    anchors.fill: parent
                                                    fillMode: Image.PreserveAspectCrop
                                                    smooth: true
                                                    source: (popup.activePlayer && popup.activePlayer.trackArtUrl) ? popup.activePlayer.trackArtUrl : ""
                                                    visible: status === Image.Ready
                                                }

                                                Text {
                                                    anchors.centerIn: parent
                                                    visible: artImg.status !== Image.Ready
                                                    text: "󰎈"
                                                    color: Theme.textDim
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 20
                                                }
                                            }

                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                Layout.minimumWidth: 0
                                                spacing: 2

                                                Text {
                                                    readonly property string cleanTitle: popup.activePlayer ? popup.singleLine(popup.activePlayer.trackTitle) : ""
                                                    text: cleanTitle.length > 0 ? cleanTitle : "No track playing"
                                                    textFormat: Text.PlainText
                                                    color: Theme.text
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: Theme.fontSizeSm
                                                    font.bold: true
                                                    maximumLineCount: 1
                                                    elide: Text.ElideRight
                                                    Layout.fillWidth: true
                                                }

                                                Text {
                                                    readonly property string cleanArtist: popup.activePlayer ? popup.singleLine(popup.activePlayer.trackArtist) : ""
                                                    visible: cleanArtist.length > 0
                                                    text: cleanArtist
                                                    textFormat: Text.PlainText
                                                    color: Theme.textMuted
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 12
                                                    maximumLineCount: 1
                                                    elide: Text.ElideRight
                                                    Layout.fillWidth: true
                                                }

                                                Text {
                                                    readonly property string cleanAlbum: popup.activePlayer ? popup.singleLine(popup.activePlayer.trackAlbum) : ""
                                                    visible: cleanAlbum.length > 0
                                                    text: cleanAlbum
                                                    textFormat: Text.PlainText
                                                    color: Theme.textDim
                                                    font.family: Theme.fontFamily
                                                    font.pixelSize: 11
                                                    maximumLineCount: 1
                                                    elide: Text.ElideRight
                                                    Layout.fillWidth: true
                                                }
                                            }
                                        }
                                    }

                                    // Seek / progress bar
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        visible: popup.activePlayer && popup.activePlayer.lengthSupported && (popup.activePlayer.length || 0) > 0
                                        spacing: 4

                                        Item {
                                            id: seekBar
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 14

                                            readonly property real ratio: {
                                                const len = popup.activePlayer ? (popup.activePlayer.length || 0) : 0;
                                                if (len <= 0) return 0;
                                                return Math.max(0, Math.min(1, popup.displayPosition / len));
                                            }

                                            function seekToX(xPos) {
                                                if (!popup.activePlayer || !popup.activePlayer.canSeek) return;
                                                const len = popup.activePlayer.length || 0;
                                                if (len <= 0) return;
                                                const r = Math.max(0, Math.min(1, xPos / Math.max(1, width)));
                                                const target = r * len;
                                                popup.displayPosition = target;
                                                popup.activePlayer.position = target;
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
                                                    width: parent.width * seekBar.ratio
                                                    radius: 3
                                                    color: Theme.accent
                                                }
                                            }

                                            Rectangle {
                                                visible: popup.activePlayer && popup.activePlayer.canSeek
                                                width: 12
                                                height: 12
                                                radius: 6
                                                anchors.verticalCenter: parent.verticalCenter
                                                x: Math.max(0, Math.min(parent.width - width, parent.width * seekBar.ratio - width / 2))
                                                color: Theme.accent
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                enabled: popup.activePlayer && popup.activePlayer.canSeek
                                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                onPressed: mouse => seekBar.seekToX(mouse.x)
                                                onPositionChanged: mouse => {
                                                    if (pressed) seekBar.seekToX(mouse.x);
                                                }
                                            }
                                        }

                                        RowLayout {
                                            Layout.fillWidth: true
                                            Text {
                                                text: popup.formatTime(popup.displayPosition)
                                                color: Theme.textDim
                                                font.family: Theme.fontMono
                                                font.pixelSize: 11
                                            }
                                            Item { Layout.fillWidth: true }
                                            Text {
                                                text: popup.formatTime(popup.activePlayer ? popup.activePlayer.length : 0)
                                                color: Theme.textDim
                                                font.family: Theme.fontMono
                                                font.pixelSize: 11
                                            }
                                        }
                                    }

                                    // Transport controls
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6

                                        Rectangle {
                                            visible: popup.activePlayer && popup.activePlayer.shuffleSupported
                                            Layout.preferredWidth: 32
                                            Layout.preferredHeight: 32
                                            radius: Theme.radiusSm
                                            color: shufMouse.containsMouse ? Theme.surfaceHover : Theme.bg
                                            border.width: 1
                                            border.color: (popup.activePlayer && popup.activePlayer.shuffle) ? Theme.ok : Theme.border

                                            Text {
                                                anchors.centerIn: parent
                                                text: "󰒟"
                                                color: (popup.activePlayer && popup.activePlayer.shuffle) ? Theme.ok : Theme.textMuted
                                                font.family: "Symbols Nerd Font"
                                                font.pixelSize: 15
                                            }

                                            MouseArea {
                                                id: shufMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (popup.activePlayer) popup.activePlayer.shuffle = !popup.activePlayer.shuffle;
                                                }
                                            }
                                        }

                                        Item { Layout.fillWidth: true }

                                        Rectangle {
                                            Layout.preferredWidth: 40
                                            Layout.preferredHeight: 34
                                            radius: Theme.radiusSm
                                            color: prevMouse.containsMouse ? Theme.surfaceHover : Theme.bg
                                            border.width: 1
                                            border.color: Theme.border
                                            opacity: (popup.activePlayer && popup.activePlayer.canGoPrevious) ? 1.0 : 0.4

                                            Text {
                                                anchors.centerIn: parent
                                                text: "󰒮"
                                                color: Theme.text
                                                font.family: "Symbols Nerd Font"
                                                font.pixelSize: 17
                                            }

                                            MouseArea {
                                                id: prevMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                enabled: popup.activePlayer && popup.activePlayer.canGoPrevious
                                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                onClicked: {
                                                    if (popup.activePlayer) popup.activePlayer.previous();
                                                }
                                            }
                                        }

                                        Rectangle {
                                            Layout.preferredWidth: 50
                                            Layout.preferredHeight: 34
                                            radius: Theme.radiusSm
                                            color: Theme.accent
                                            border.width: 1
                                            border.color: Theme.accent

                                            Text {
                                                anchors.centerIn: parent
                                                text: (popup.activePlayer && popup.activePlayer.isPlaying) ? "󰏤" : "󰐊"
                                                color: Theme.accentText
                                                font.family: "Symbols Nerd Font"
                                                font.pixelSize: 19
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (popup.activePlayer) popup.activePlayer.togglePlaying();
                                                }
                                            }
                                        }

                                        Rectangle {
                                            Layout.preferredWidth: 40
                                            Layout.preferredHeight: 34
                                            radius: Theme.radiusSm
                                            color: nextMouse.containsMouse ? Theme.surfaceHover : Theme.bg
                                            border.width: 1
                                            border.color: Theme.border
                                            opacity: (popup.activePlayer && popup.activePlayer.canGoNext) ? 1.0 : 0.4

                                            Text {
                                                anchors.centerIn: parent
                                                text: "󰒭"
                                                color: Theme.text
                                                font.family: "Symbols Nerd Font"
                                                font.pixelSize: 17
                                            }

                                            MouseArea {
                                                id: nextMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                enabled: popup.activePlayer && popup.activePlayer.canGoNext
                                                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                                                onClicked: {
                                                    if (popup.activePlayer) popup.activePlayer.next();
                                                }
                                            }
                                        }

                                        Item { Layout.fillWidth: true }

                                        Rectangle {
                                            visible: popup.activePlayer && popup.activePlayer.loopSupported
                                            Layout.preferredWidth: 32
                                            Layout.preferredHeight: 32
                                            radius: Theme.radiusSm
                                            color: loopMouse.containsMouse ? Theme.surfaceHover : Theme.bg
                                            border.width: 1
                                            border.color: (popup.activePlayer && popup.activePlayer.loopState !== MprisLoopState.None) ? Theme.ok : Theme.border

                                            Text {
                                                anchors.centerIn: parent
                                                text: (popup.activePlayer && popup.activePlayer.loopState === MprisLoopState.Track) ? "󰑘" : "󰑖"
                                                color: (popup.activePlayer && popup.activePlayer.loopState !== MprisLoopState.None) ? Theme.ok : Theme.textMuted
                                                font.family: "Symbols Nerd Font"
                                                font.pixelSize: 15
                                            }

                                            MouseArea {
                                                id: loopMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (!popup.activePlayer) return;
                                                    const cur = popup.activePlayer.loopState;
                                                    if (cur === MprisLoopState.None) popup.activePlayer.loopState = MprisLoopState.Playlist;
                                                    else if (cur === MprisLoopState.Playlist) popup.activePlayer.loopState = MprisLoopState.Track;
                                                    else popup.activePlayer.loopState = MprisLoopState.None;
                                                }
                                            }
                                        }
                                    }

                                    // Scrollable stream volume controls for the selected media app
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        visible: popup.activePlayerStreams.length > 0
                                        spacing: 6

                                        Rectangle {
                                            Layout.fillWidth: true
                                            height: 1
                                            color: Theme.border
                                        }

                                        Text {
                                            visible: popup.activePlayerStreams.length > 1
                                            textFormat: Text.PlainText
                                            text: `${popup.playerShortName(popup.activePlayer).toUpperCase()} STREAMS (${popup.activePlayerStreams.length})`
                                            color: Theme.textDim
                                            font.family: Theme.fontFamily
                                            font.pixelSize: 10
                                            font.bold: true
                                        }

                                        Item {
                                            Layout.fillWidth: true
                                            implicitHeight: Math.min(168, mediaStreamsCol.implicitHeight)

                                            Flickable {
                                                id: mediaStreamsFlick
                                                anchors.fill: parent
                                                clip: true
                                                contentWidth: width
                                                contentHeight: mediaStreamsCol.implicitHeight
                                                flickableDirection: Flickable.VerticalFlick
                                                boundsBehavior: Flickable.StopAtBounds
                                                interactive: contentHeight > height

                                                ColumnLayout {
                                                    id: mediaStreamsCol
                                                    width: mediaStreamsFlick.width - (mediaStreamsFlick.contentHeight > mediaStreamsFlick.height + 1 ? 8 : 0)
                                                    spacing: 5

                                                    Repeater {
                                                        model: popup.activePlayerStreams
                                                        Rectangle {
                                                            id: mediaStreamCard
                                                            required property var modelData
                                                            readonly property string primaryText: popup.nodePrimaryLabel(modelData)
                                                            readonly property string detailText: popup.nodeDetailLabel(modelData)
                                                            readonly property bool isMuted: (modelData && modelData.audio) ? modelData.audio.muted : false
                                                            readonly property real vol: (modelData && modelData.audio) ? (modelData.audio.volume || 0) : 0
                                                            readonly property bool isCurrent: popup.activePlayerStreams.length > 1 && popup.streamMatchesTrack(popup.activePlayer, modelData)

                                                            Layout.fillWidth: true
                                                            implicitHeight: mediaStreamCol.implicitHeight + 12
                                                            radius: Theme.radiusSm
                                                            color: Theme.bg
                                                            border.width: 1
                                                            border.color: isCurrent ? Theme.ok : (isMuted ? Theme.danger : Theme.border)

                                                            ColumnLayout {
                                                                id: mediaStreamCol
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
                                                                        text: mediaStreamCard.isMuted ? "󰖁" : (mediaStreamCard.isCurrent ? "󰐊" : "󰎈")
                                                                        color: mediaStreamCard.isMuted ? Theme.danger : (mediaStreamCard.isCurrent ? Theme.ok : Theme.textMuted)
                                                                        font.family: Theme.fontFamily
                                                                        font.pixelSize: 13

                                                                        MouseArea {
                                                                            anchors.fill: parent
                                                                            cursorShape: Qt.PointingHandCursor
                                                                            onClicked: {
                                                                                if (mediaStreamCard.modelData && mediaStreamCard.modelData.audio) {
                                                                                    mediaStreamCard.modelData.audio.muted = !mediaStreamCard.modelData.audio.muted;
                                                                                }
                                                                            }
                                                                        }
                                                                    }
                                                                    Text {
                                                                        text: mediaStreamCard.detailText.length > 0 ? mediaStreamCard.detailText : mediaStreamCard.primaryText
                                                                        textFormat: Text.PlainText
                                                                        color: Theme.text
                                                                        font.family: Theme.fontFamily
                                                                        font.pixelSize: Theme.fontSizeSm
                                                                        maximumLineCount: 1
                                                                        elide: Text.ElideRight
                                                                        Layout.fillWidth: true
                                                                    }
                                                                    Text {
                                                                        readonly property int pct: Math.round(mediaStreamCard.vol * 100)
                                                                        text: mediaStreamCard.isMuted ? "MUTE" : `${pct}%`
                                                                        color: mediaStreamCard.isMuted ? Theme.danger : Theme.textDim
                                                                        font.family: Theme.fontFamily
                                                                        font.pixelSize: Theme.fontSizeSm
                                                                    }
                                                                }

                                                                VolumeSlider {
                                                                    value: mediaStreamCard.vol
                                                                    muted: mediaStreamCard.isMuted
                                                                    onValueEdited: nextValue => {
                                                                        if (mediaStreamCard.modelData && mediaStreamCard.modelData.audio) {
                                                                            mediaStreamCard.modelData.audio.muted = false;
                                                                            mediaStreamCard.modelData.audio.volume = nextValue;
                                                                        }
                                                                    }
                                                                }
                                                            }
                                                        }
                                                    }
                                                }
                                            }

                                            Rectangle {
                                                visible: mediaStreamsFlick.contentHeight > mediaStreamsFlick.height + 1
                                                anchors.right: parent.right
                                                y: mediaStreamsFlick.contentHeight > 0 ? (mediaStreamsFlick.contentY / mediaStreamsFlick.contentHeight) * mediaStreamsFlick.height : 0
                                                width: 3
                                                height: mediaStreamsFlick.contentHeight > 0 ? Math.max(20, (mediaStreamsFlick.height / mediaStreamsFlick.contentHeight) * mediaStreamsFlick.height) : 0
                                                radius: 2
                                                color: Theme.borderActive
                                                opacity: 0.7
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    visible: bodyFlick.contentHeight > bodyFlick.height + 1
                    anchors.right: parent.right
                    y: bodyFlick.contentHeight > 0 ? (bodyFlick.contentY / bodyFlick.contentHeight) * bodyFlick.height : 0
                    width: 3
                    height: bodyFlick.contentHeight > 0 ? Math.max(24, (bodyFlick.height / bodyFlick.contentHeight) * bodyFlick.height) : 0
                    radius: 2
                    color: Theme.borderActive
                    opacity: 0.7
                }
            }

            // Footer (pinned)
            RowLayout {
                id: footerRow
                Layout.fillWidth: true
                Rectangle {
                    Layout.preferredWidth: mixerLabel.implicitWidth + 16
                    Layout.preferredHeight: 28
                    radius: Theme.radiusSm
                    color: mixerMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.width: 1
                    border.color: Theme.border
                    Text {
                        id: mixerLabel
                        anchors.centerIn: parent
                        text: "pavucontrol"
                        color: Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                    }
                    MouseArea {
                        id: mixerMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            popup.open = false;
                            Quickshell.execDetached(["pavucontrol"]);
                        }
                    }
                }
                Item { Layout.fillWidth: true }
                Text {
                    text: `${popup.outputDevices.length} out · ${popup.audioStreams.length} stream${popup.audioStreams.length === 1 ? "" : "s"}`
                    color: Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSm
                }
            }
        }
    }
}
