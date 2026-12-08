import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Mpris

PanelWindow {
    id: popup

    property bool open: false
    property int anchorRightMargin: 10
    property string selectedDbusName: ""
    property real displayPosition: 0

    visible: open && activePlayer !== null

    anchors {
        top: true
        right: true
    }

    margins {
        top: Theme.barHeight + 6
        right: Math.max(10, anchorRightMargin)
    }

    implicitWidth: 400
    implicitHeight: Math.min(560, contentCol.implicitHeight + 28)
    color: "transparent"

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "quickshell-media"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    exclusionMode: ExclusionMode.Ignore

    HyprlandFocusGrab {
        active: popup.visible
        windows: [popup]
        onCleared: popup.open = false
    }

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

    onActivePlayerChanged: syncPosition()
    onOpenChanged: {
        if (open) syncPosition();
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
        onTriggered: {
            if (popup.activePlayer) {
                const len = popup.activePlayer.length || 0;
                const next = popup.displayPosition + 1;
                popup.displayPosition = len > 0 ? Math.min(len, next) : next;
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

            // Header + compact pager (scales cleanly for any number of players)
            RowLayout {
                Layout.fillWidth: true
                spacing: 6

                Text {
                    text: popup.activePlayer ? (popup.activePlayer.identity || "MEDIA").toUpperCase() : "MEDIA"
                    color: Theme.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSize
                    font.bold: true
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                // Compact ‹ 1/3 › player pager when multiple players exist
                RowLayout {
                    visible: popup.controllablePlayers.length > 1
                    spacing: 4

                    Rectangle {
                        Layout.preferredWidth: 24
                        Layout.preferredHeight: 24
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
                        font.pixelSize: 12
                    }

                    Rectangle {
                        Layout.preferredWidth: 24
                        Layout.preferredHeight: 24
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

            // Now playing card (artwork + metadata; click to focus player window)
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: 86
                radius: Theme.radiusSm
                color: nowPlayingMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                border.width: 1
                border.color: nowPlayingMouse.containsMouse ? Theme.borderActive : Theme.border

                MouseArea {
                    id: nowPlayingMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: popup.focusPlayer(popup.activePlayer)
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.margins: 9
                    spacing: 12

                    // Album artwork
                    Rectangle {
                        Layout.preferredWidth: 68
                        Layout.preferredHeight: 68
                        radius: Theme.radiusSm
                        color: Theme.bg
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
                            font.pixelSize: 22
                        }
                    }

                    // Track info
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 3

                        Text {
                            text: (popup.activePlayer && popup.activePlayer.trackTitle) ? popup.activePlayer.trackTitle : "No track playing"
                            color: Theme.text
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSize
                            font.bold: true
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            visible: text.length > 0
                            text: (popup.activePlayer && popup.activePlayer.trackArtist) ? popup.activePlayer.trackArtist : ""
                            color: Theme.textMuted
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            visible: text.length > 0
                            text: (popup.activePlayer && popup.activePlayer.trackAlbum) ? popup.activePlayer.trackAlbum : ""
                            color: Theme.textDim
                            font.family: Theme.fontFamily
                            font.pixelSize: 11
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

                // Shuffle
                Rectangle {
                    visible: popup.activePlayer && popup.activePlayer.shuffleSupported
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    radius: Theme.radiusSm
                    color: shufMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.width: 1
                    border.color: (popup.activePlayer && popup.activePlayer.shuffle) ? Theme.ok : Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: "󰒟"
                        color: (popup.activePlayer && popup.activePlayer.shuffle) ? Theme.ok : Theme.textMuted
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 16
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

                // Previous
                Rectangle {
                    Layout.preferredWidth: 42
                    Layout.preferredHeight: 36
                    radius: Theme.radiusSm
                    color: prevMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.width: 1
                    border.color: Theme.border
                    opacity: (popup.activePlayer && popup.activePlayer.canGoPrevious) ? 1.0 : 0.4

                    Text {
                        anchors.centerIn: parent
                        text: "󰒮"
                        color: Theme.text
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 18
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

                // Play / Pause
                Rectangle {
                    Layout.preferredWidth: 52
                    Layout.preferredHeight: 36
                    radius: Theme.radiusSm
                    color: Theme.accent
                    border.width: 1
                    border.color: Theme.accent

                    Text {
                        anchors.centerIn: parent
                        text: (popup.activePlayer && popup.activePlayer.isPlaying) ? "󰏤" : "󰐊"
                        color: Theme.accentText
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 20
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (popup.activePlayer) popup.activePlayer.togglePlaying();
                        }
                    }
                }

                // Next
                Rectangle {
                    Layout.preferredWidth: 42
                    Layout.preferredHeight: 36
                    radius: Theme.radiusSm
                    color: nextMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.width: 1
                    border.color: Theme.border
                    opacity: (popup.activePlayer && popup.activePlayer.canGoNext) ? 1.0 : 0.4

                    Text {
                        anchors.centerIn: parent
                        text: "󰒭"
                        color: Theme.text
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 18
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

                // Loop
                Rectangle {
                    visible: popup.activePlayer && popup.activePlayer.loopSupported
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    radius: Theme.radiusSm
                    color: loopMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                    border.width: 1
                    border.color: (popup.activePlayer && popup.activePlayer.loopState !== MprisLoopState.None) ? Theme.ok : Theme.border

                    Text {
                        anchors.centerIn: parent
                        text: (popup.activePlayer && popup.activePlayer.loopState === MprisLoopState.Track) ? "󰑘" : "󰑖"
                        color: (popup.activePlayer && popup.activePlayer.loopState !== MprisLoopState.None) ? Theme.ok : Theme.textMuted
                        font.family: "Symbols Nerd Font"
                        font.pixelSize: 16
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

            // Vertical player selector list when multiple players are active
            ColumnLayout {
                Layout.fillWidth: true
                visible: popup.controllablePlayers.length > 1
                spacing: 4

                Text {
                    text: "PLAYERS"
                    color: Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: 11
                    font.bold: true
                }

                ListView {
                    Layout.fillWidth: true
                    implicitHeight: Math.min(160, contentHeight)
                    clip: true
                    spacing: 5
                    boundsBehavior: Flickable.StopAtBounds
                    model: popup.controllablePlayers

                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool selected: popup.activePlayer && popup.activePlayer.dbusName === modelData.dbusName
                        width: ListView.view.width
                        height: 34
                        radius: Theme.radiusSm
                        color: pRowMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                        border.width: 1
                        border.color: selected ? Theme.borderActive : Theme.border

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 8
                            anchors.rightMargin: 8
                            spacing: 6

                            Text {
                                text: modelData.isPlaying ? "󰏤" : "󰐊"
                                color: modelData.isPlaying ? Theme.ok : Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: 12
                            }

                            Text {
                                text: modelData.identity || "Player"
                                color: selected ? Theme.text : Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSm
                                font.bold: selected
                            }

                            Text {
                                text: modelData.trackTitle || ""
                                color: Theme.textDim
                                font.family: Theme.fontFamily
                                font.pixelSize: 10
                                elide: Text.ElideRight
                                horizontalAlignment: Text.AlignRight
                                Layout.fillWidth: true
                            }
                        }

                        MouseArea {
                            id: pRowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: popup.selectedDbusName = modelData.dbusName
                        }
                    }
                }
            }
        }
    }
}
