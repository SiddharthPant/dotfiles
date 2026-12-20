import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Bluetooth
import Quickshell.Services.Pipewire
import Quickshell.Services.SystemTray
import Quickshell.Widgets

PanelWindow {
    id: bar

    property int notificationCount: 0
    property bool notificationsDnd: false
    property bool notificationsOpen: false
    property bool clipboardOpen: false
    property bool statsOpen: false
    property bool audioOpen: false
    property bool bluetoothOpen: false
    property int btConnectedCount: 0
    property bool networkOpen: false
    property bool powerOpen: false
    property bool mouseOpen: false
    property bool windowOpen: false
    property bool keepAwakeOpen: false
    property alias sysStats: stats
    property alias razerMouse: mouseStats
    property alias keepAwake: keepAwakeCtrl

    signal toggleMediaPopup(int rightMargin)
    signal toggleMousePopup(int rightMargin)
    signal toggleWindowPopup(int leftMargin)
    signal toggleStatsPopup(int rightMargin)
    signal toggleAudioPopup(int rightMargin)
    signal toggleBluetoothPopup(int rightMargin)
    signal toggleNetworkPopup(int rightMargin)
    signal toggleKeepAwakePopup(int rightMargin)
    signal togglePowerPopup(int rightMargin)
    signal toggleClipboardPopup(int rightMargin)
    signal toggleLauncher()
    signal toggleNotifications()
    signal toggleNotificationsDnd()
    signal closePopups()

    function toggleClipboard() {
        toggleClipboardPopup(rightMarginFor(clipboardPill));
    }

    function rightMarginFor(item) {
        if (!item) return 10;
        const p = item.mapToItem(null, item.width, 0);
        return Math.max(10, Math.round(bar.width - p.x));
    }

    function leftMarginFor(item) {
        if (!item) return 10;
        const p = item.mapToItem(null, 0, 0);
        return Math.max(10, Math.round(p.x));
    }

    anchors {
        top: true
        left: true
        right: true
    }

    implicitHeight: Theme.barHeight
    color: Theme.bg

    // Track default audio sink so audio.volume and audio.muted stay live
    PwObjectTracker {
        objects: Pipewire.defaultAudioSink ? [Pipewire.defaultAudioSink] : []
    }

    SysStats {
        id: stats
    }

    RazerMouse {
        id: mouseStats
    }

    KeepAwake {
        id: keepAwakeCtrl
        inhibitWindow: bar
    }

    readonly property var defaultSink: Pipewire.defaultAudioSink
    readonly property bool audioMuted: defaultSink && defaultSink.audio ? defaultSink.audio.muted : true
    readonly property int audioVolume: defaultSink && defaultSink.audio ? Math.round((defaultSink.audio.volume || 0) * 100) : 0

    property var wiredDevice: null
    property var wifiDevice: null
    readonly property var activeWifiNetwork: wifiDevice?.networks.values.find(n => n.connected) || null

    function singleLine(s) {
        return (s || "").replace(/\s+/g, " ").trim();
    }

    property var activeMediaPlayer: null

    function isWorkspaceWindow(win) {
        if (!win) return false;
        const ipc = win.lastIpcObject || ({});
        if (ipc.pinned) return false;
        const appId = win.wayland?.appId || ipc.class || ipc.initialClass || "";
        if (appId.startsWith("ardia-pip-")) return false;
        const title = win.title || ipc.title || "";
        return !/^Picture[- ]in[- ][Pp]icture$/.test(title);
    }

    // Quickshell can retain stale workspace objects and window lists after an ID change.
    readonly property var windowsByWorkspace: {
        const windows = new Map();
        for (const win of Hyprland.toplevels.values) {
            if (!isWorkspaceWindow(win)) continue;
            const id = win.workspace?.id;
            if (!(id > 0)) continue;
            if (!windows.has(id)) windows.set(id, []);
            windows.get(id).push(win);
        }
        return windows;
    }

    readonly property var numberedWorkspaces: {
        const all = Hyprland.workspaces ? Hyprland.workspaces.values : [];
        const list = [];
        for (let i = 0; i < all.length; i++) {
            const ws = all[i];
            if (ws && ws.id > 0 && (ws.active || windowsByWorkspace.has(ws.id) || ws.lastIpcObject?.ispersistent))
                list.push(ws);
        }
        list.sort((a, b) => a.id - b.id);
        return list;
    }

    function workspaceApps(windows) {
        // The desktop catalog can finish loading after Hyprland reports its windows.
        const catalogReady = DesktopEntries.applications.values.length > 0;
        const apps = new Map();
        for (const win of windows) {
            if (!win) continue;
            const appId = win.wayland?.appId || win.lastIpcObject.class || win.lastIpcObject.initialClass;
            const entry = catalogReady && appId ? DesktopEntries.heuristicLookup(appId) : null;
            const key = entry?.id || appId || win.address;
            if (apps.has(key)) {
                apps.get(key).count++;
                continue;
            }
            const icon = entry?.icon || appId || "application-x-executable";
            apps.set(key, {
                name: entry?.name || appId || "Unknown app",
                source: icon.startsWith("/") ? "file://" + icon : Quickshell.iconPath(icon, "application-x-executable"),
                count: 1
            });
        }
        return Array.from(apps.values());
    }

    // Bottom hairline divider
    Rectangle {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 1
        color: Theme.border
    }

    // Centered 12h clock + notifications pill (stays dead-center on ultrawide)
    Rectangle {
        id: centerClockPill
        anchors.verticalCenter: parent.verticalCenter
        x: Math.round(Math.min((bar.width - width) / 2, bar.width - statusRow.implicitWidth - width - 18))
        visible: x > workspaces.implicitWidth + 18
        z: 2
        height: 26
        width: clockNotifRow.implicitWidth + 18
        radius: Theme.radiusSm
        color: clockNotifMouse.containsMouse ? Theme.surfaceHover : "transparent"
        border.width: (bar.notificationsOpen || bar.notificationsDnd || clockNotifMouse.containsMouse) ? 1 : 0
        border.color: bar.notificationsOpen
            ? Theme.borderActive
            : (bar.notificationsDnd ? Theme.warn : Theme.border)

        Row {
            id: clockNotifRow
            anchors.centerIn: parent
            spacing: 8

            Text {
                id: clockLabel
                color: Theme.text
                font.family: Theme.fontMono
                font.pixelSize: Theme.fontSize
                font.bold: true
                anchors.verticalCenter: parent.verticalCenter

                SystemClock { id: clock; precision: SystemClock.Minutes }
                text: Qt.formatDateTime(clock.date, "ddd dd MMM  h:mm AP")
            }

            Row {
                spacing: 4
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    text: bar.notificationsDnd ? "󰂛" : (bar.notificationCount > 0 ? "󰂞" : "󰂚")
                    color: bar.notificationsDnd
                        ? Theme.warn
                        : (bar.notificationCount > 0 ? Theme.accent : Theme.textDim)
                    font.family: Theme.fontFamily
                    font.pixelSize: 17
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    visible: bar.notificationCount > 0
                    text: `${bar.notificationCount}`
                    color: bar.notificationsDnd ? Theme.warn : Theme.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSm
                    anchors.verticalCenter: parent.verticalCenter
                }
            }
        }

        MouseArea {
            id: clockNotifMouse
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: Qt.PointingHandCursor
            onClicked: mouse => {
                if (mouse.button === Qt.RightButton) {
                    bar.toggleNotificationsDnd();
                } else {
                    bar.toggleNotifications();
                }
            }
        }
    }

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        spacing: 8

        Row {
            id: workspaces
            spacing: 4
            Layout.alignment: Qt.AlignVCenter

            // Reserve space for the clock when many workspaces are open.
            readonly property int iconLimit: Math.max(0, Math.floor(
                ((centerClockPill.x - 36) / Math.max(1, bar.numberedWorkspaces.length) - 30) / 23))

            Repeater {
                model: bar.numberedWorkspaces
                Rectangle {
                    id: ws
                    required property var modelData
                    readonly property var apps: bar.workspaceApps(bar.windowsByWorkspace.get(modelData.id) || [])
                    width: Math.max(26, Theme.snapEven(wsContents.implicitWidth + 16))
                    height: 26
                    radius: Theme.radiusSm
                    color: modelData.focused
                        ? Theme.accent
                        : (wsMouse.containsMouse ? Theme.surfaceHover : Theme.surface)
                    border.width: modelData.focused ? 0 : 1
                    border.color: modelData.urgent ? Theme.danger : Theme.border

                    Row {
                        id: wsContents
                        anchors.centerIn: parent
                        spacing: 5

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            textFormat: Text.PlainText
                            text: ws.modelData.name
                            color: ws.modelData.focused
                                ? Theme.accentText
                                : (ws.modelData.urgent ? Theme.danger : Theme.textMuted)
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                            font.bold: ws.modelData.focused
                        }

                        Repeater {
                            model: ws.apps.slice(0, workspaces.iconLimit)
                            IconImage {
                                required property var modelData
                                anchors.verticalCenter: parent.verticalCenter
                                width: 18
                                height: 18
                                source: modelData.source
                            }
                        }
                    }

                    Timer {
                        id: hoverDelay
                        interval: 350
                        onTriggered: wsMouse.showDetails = wsMouse.containsMouse
                    }

                    PopupWindow {
                        anchor.item: ws
                        anchor.edges: Edges.Bottom | Edges.Left
                        anchor.gravity: Edges.Bottom | Edges.Right
                        anchor.margins.bottom: 10
                        grabFocus: false
                        visible: wsMouse.showDetails && ws.apps.length > 0
                        implicitWidth: Theme.snapEven(appNames.implicitWidth + 24)
                        implicitHeight: Theme.snapEven(appNames.implicitHeight + 16)
                        color: "transparent"

                        Rectangle {
                            anchors.fill: parent
                            color: Theme.bg
                            radius: Theme.radius
                            border.color: Theme.borderActive

                            Text {
                                id: appNames
                                anchors.centerIn: parent
                                textFormat: Text.PlainText
                                text: ws.apps.map(app => app.name + "  × " + app.count).join("\n")
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSm
                                lineHeight: 1.25
                                color: Theme.text
                            }
                        }
                    }

                    MouseArea {
                        id: wsMouse
                        property bool showDetails: false
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onEntered: hoverDelay.restart()
                        onExited: showDetails = false
                        onClicked: modelData.activate()
                        onWheel: wheel => {
                            if (wheel.angleDelta.y > 0) Hyprland.dispatch('hl.dsp.focus({ workspace = "e-1" })');
                            else if (wheel.angleDelta.y < 0) Hyprland.dispatch('hl.dsp.focus({ workspace = "e+1" })');
                        }
                    }
                }
            }
        }

        // Subtle separator
        Rectangle {
            visible: activeTitle.text.length > 0
            Layout.preferredWidth: 1
            Layout.preferredHeight: 12
            color: Theme.border
            Layout.alignment: Qt.AlignVCenter
        }

        // Active window title pill (clickable window actions menu)
        Rectangle {
            id: activeWindowPill
            visible: activeTitle.text.length > 0
            Layout.preferredHeight: 26
            Layout.preferredWidth: Math.min(480, activeWindowRow.implicitWidth + 16)
            Layout.maximumWidth: Math.max(0, Math.min(480, centerClockPill.x - workspaces.implicitWidth - 36))
            Layout.alignment: Qt.AlignVCenter
            radius: Theme.radiusSm
            color: (bar.windowOpen || activeWindowMouse.containsMouse) ? Theme.surfaceHover : "transparent"
            border.width: (bar.windowOpen || activeWindowMouse.containsMouse) ? 1 : 0
            border.color: bar.windowOpen ? Theme.borderActive : Theme.border

            RowLayout {
                id: activeWindowRow
                anchors.fill: parent
                anchors.leftMargin: 8
                anchors.rightMargin: 8
                spacing: 6

                Text {
                    id: activeTitle
                    Layout.fillWidth: true
                    elide: Text.ElideRight
                    textFormat: Text.PlainText
                    text: Hyprland.activeToplevel ? (Hyprland.activeToplevel.title || "") : ""
                    color: (bar.windowOpen || activeWindowMouse.containsMouse) ? Theme.text : Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontSizeSm
                }

                Text {
                    text: "󰅀"
                    color: bar.windowOpen ? Theme.text : Theme.textDim
                    font.family: Theme.fontFamily
                    font.pixelSize: 13
                }
            }

            MouseArea {
                id: activeWindowMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: bar.toggleWindowPopup(bar.leftMarginFor(activeWindowPill))
            }
        }

        Item { Layout.fillWidth: true }

        Row {
            id: statusRow
            spacing: 6
            Layout.alignment: Qt.AlignVCenter

            // System Tray
            Row {
                spacing: 4
                anchors.verticalCenter: parent.verticalCenter
                visible: SystemTray.items.values.length > 0

                Repeater {
                    model: SystemTray.items
                    Rectangle {
                        id: trayPill
                        required property var modelData
                        width: 28
                        height: 26
                        radius: Theme.radiusSm
                        color: trayMouse.containsMouse ? Theme.surfaceHover : "transparent"

                        QsMenuAnchor {
                            id: trayMenuAnchor
                            menu: trayPill.modelData.menu
                            anchor.item: trayPill
                            anchor.edges: Edges.Bottom
                            anchor.gravity: Edges.Bottom
                        }

                        IconImage {
                            anchors.centerIn: parent
                            width: 18
                            height: 18
                            source: modelData.icon
                        }

                        MouseArea {
                            id: trayMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton && modelData.hasMenu) {
                                    bar.closePopups();
                                    trayMenuAnchor.open();
                                } else if (mouse.button === Qt.MiddleButton) {
                                    modelData.secondaryActivate();
                                } else if (modelData.onlyMenu && modelData.hasMenu) {
                                    bar.closePopups();
                                    trayMenuAnchor.open();
                                } else {
                                    modelData.activate();
                                }
                            }
                        }
                    }
                }
            }

            PanelIconButton {
                id: clipboardPill
                glyph: "󰅌"
                selected: bar.clipboardOpen
                onClicked: bar.toggleClipboard()
            }

            // Mouse battery pill (OpenRazer — visible when mouse is detected)
            Rectangle {
                id: mousePill
                visible: mouseStats.available && mouseStats.battery >= 0
                height: 26
                width: mouseRow.implicitWidth + 14
                radius: Theme.radiusSm
                color: mousePillMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                border.width: 1
                border.color: bar.mouseOpen
                    ? Theme.borderActive
                    : (mouseStats.battery <= 15 && !mouseStats.charging ? Theme.danger : Theme.border)
                anchors.verticalCenter: parent.verticalCenter

                Row {
                    id: mouseRow
                    anchors.centerIn: parent
                    spacing: 4
                    Text {
                        text: mouseStats.charging ? "󰍽󱐋" : "󰍽"
                        color: mouseStats.batteryColor(Theme.textMuted)
                        font.family: Theme.fontFamily
                        font.pixelSize: 17
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        text: `${mouseStats.battery}%`
                        color: mouseStats.batteryColor(Theme.text)
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: mousePillMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: bar.toggleMousePopup(bar.rightMarginFor(mousePill))
                }
            }

            // CPU / MEM / GPU compact pill
            Rectangle {
                id: statsPill
                height: 26
                width: statsText.implicitWidth + 16
                radius: Theme.radiusSm
                color: statsMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                border.width: 1
                border.color: bar.statsOpen ? Theme.borderActive : Theme.border
                anchors.verticalCenter: parent.verticalCenter

                Text {
                    id: statsText
                    anchors.centerIn: parent
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeSm
                    color: Theme.textMuted
                    text: stats.hasGpu
                        ? `CPU ${stats.cpuPercent}%  MEM ${stats.memPercent}%  GPU ${stats.gpuPercent}% ${stats.gpuTemp}°`
                        : `CPU ${stats.cpuPercent}%  MEM ${stats.memPercent}%`
                }

                MouseArea {
                    id: statsMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            Quickshell.execDetached(["resources"]);
                        } else {
                            bar.toggleStatsPopup(bar.rightMarginFor(statsPill));
                        }
                    }
                }
            }

            // Network pill (NetworkManager via Quickshell.Networking + live throughput)
            Rectangle {
                id: netPill
                height: 26
                width: netRow.implicitWidth + 14
                radius: Theme.radiusSm
                color: netMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                border.width: 1
                border.color: bar.networkOpen ? Theme.borderActive : Theme.border
                anchors.verticalCenter: parent.verticalCenter

                readonly property bool wiredUp: bar.wiredDevice ? bar.wiredDevice.connected : false
                readonly property bool wifiUp: bar.activeWifiNetwork !== null
                readonly property bool connected: wiredUp || wifiUp || stats.netActive

                TextMetrics {
                    id: netRateMetrics
                    font.family: Theme.fontMono
                    font.pixelSize: Theme.fontSizeSm
                    text: "99.9 MB/s"
                }

                Row {
                    id: netRow
                    anchors.centerIn: parent
                    spacing: 6
                    Row {
                        spacing: 5
                        anchors.verticalCenter: parent.verticalCenter
                        Text {
                            textFormat: Text.PlainText
                            text: netPill.wiredUp ? "󰈀" : (netPill.wifiUp ? "󰖩" : (stats.netActive ? "󰈀" : "󰖪"))
                            color: netPill.connected ? Theme.ok : Theme.textDim
                            font.family: Theme.fontFamily
                            font.pixelSize: 17
                            anchors.verticalCenter: parent.verticalCenter
                        }
                        Text {
                            textFormat: Text.PlainText
                            text: netPill.wiredUp
                                ? "ETH"
                                : (netPill.wifiUp ? bar.activeWifiNetwork.name : (stats.netActive ? stats.netIface : "OFF"))
                            color: netPill.connected ? Theme.text : Theme.textDim
                            font.family: Theme.fontFamily
                            font.pixelSize: Theme.fontSizeSm
                            anchors.verticalCenter: parent.verticalCenter
                        }
                    }

                    Rectangle {
                        visible: netPill.connected
                        width: 1
                        height: 12
                        color: Theme.border
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Row {
                        visible: netPill.connected
                        spacing: 10
                        anchors.verticalCenter: parent.verticalCenter

                        Row {
                            spacing: 2
                            anchors.verticalCenter: parent.verticalCenter
                            Text {
                                text: "↓"
                                color: stats.netRxBytesPerSec >= 1024 ? Theme.ok : Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fontSizeSm
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                width: Math.ceil(netRateMetrics.advanceWidth)
                                horizontalAlignment: Text.AlignRight
                                text: stats.netRxText
                                color: stats.netRxBytesPerSec >= 1024 ? Theme.text : Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fontSizeSm
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Row {
                            spacing: 2
                            anchors.verticalCenter: parent.verticalCenter
                            Text {
                                text: "↑"
                                color: stats.netTxBytesPerSec >= 1024 ? Theme.accent : Theme.textDim
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fontSizeSm
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                width: Math.ceil(netRateMetrics.advanceWidth)
                                horizontalAlignment: Text.AlignRight
                                text: stats.netTxText
                                color: stats.netTxBytesPerSec >= 1024 ? Theme.text : Theme.textMuted
                                font.family: Theme.fontMono
                                font.pixelSize: Theme.fontSizeSm
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }
                    }
                }

                MouseArea {
                    id: netMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: bar.toggleNetworkPopup(bar.rightMarginFor(netPill))
                }
            }

            // Merged Media (MPRIS) + Audio (PipeWire) pill
            Rectangle {
                id: mediaAudioPill
                height: 26
                width: mediaAudioRow.implicitWidth + 4
                radius: Theme.radiusSm
                color: Theme.surface
                border.width: 1
                border.color: bar.audioOpen
                    ? Theme.borderActive
                    : (bar.audioMuted ? Theme.danger : Theme.border)
                anchors.verticalCenter: parent.verticalCenter

                Row {
                    id: mediaAudioRow
                    anchors.centerIn: parent
                    spacing: 2

                    // Media segment (visible when a controllable MPRIS player is active)
                    Rectangle {
                        visible: bar.activeMediaPlayer !== null
                        height: 22
                        width: mediaRow.implicitWidth + 10
                        radius: Math.max(2, Theme.radiusSm - 1)
                        color: (mediaPlayMouse.containsMouse || mediaPillMouse.containsMouse)
                            ? Theme.surfaceHover
                            : "transparent"
                        anchors.verticalCenter: parent.verticalCenter
                        clip: true

                        Row {
                            id: mediaRow
                            anchors.centerIn: parent
                            spacing: 5

                            // Direct 1-click Play/Pause button
                            Item {
                                width: 18
                                height: 20
                                anchors.verticalCenter: parent.verticalCenter

                                Text {
                                    anchors.centerIn: parent
                                    text: (bar.activeMediaPlayer && bar.activeMediaPlayer.isPlaying) ? "󰏤" : "󰐊"
                                    color: (bar.activeMediaPlayer && bar.activeMediaPlayer.isPlaying) ? Theme.ok : Theme.text
                                    font.family: Theme.fontFamily
                                    font.pixelSize: 17
                                }

                                MouseArea {
                                    id: mediaPlayMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        if (bar.activeMediaPlayer) bar.activeMediaPlayer.togglePlaying();
                                    }
                                }
                            }

                            // Track label (click to open unified Audio & Media popup scrolled to Media)
                            Text {
                                readonly property string rawTitle: bar.activeMediaPlayer
                                    ? (bar.singleLine(bar.activeMediaPlayer.trackTitle) || bar.singleLine(bar.activeMediaPlayer.identity) || "Media")
                                    : ""
                                readonly property string rawArtist: bar.activeMediaPlayer ? bar.singleLine(bar.activeMediaPlayer.trackArtist) : ""
                                text: rawArtist.length > 0 ? `${rawTitle} · ${rawArtist}` : rawTitle
                                textFormat: Text.PlainText
                                width: Math.min(implicitWidth, 210)
                                maximumLineCount: 1
                                elide: Text.ElideRight
                                clip: true
                                color: (bar.activeMediaPlayer && bar.activeMediaPlayer.isPlaying) ? Theme.text : Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSm
                                anchors.verticalCenter: parent.verticalCenter

                                MouseArea {
                                    id: mediaPillMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: mouse => {
                                        if (mouse.button === Qt.MiddleButton) {
                                            if (bar.activeMediaPlayer) bar.activeMediaPlayer.togglePlaying();
                                        } else if (mouse.button === Qt.RightButton) {
                                            if (bar.activeMediaPlayer && bar.activeMediaPlayer.canGoNext) bar.activeMediaPlayer.next();
                                        } else {
                                            bar.toggleMediaPopup(bar.rightMarginFor(mediaAudioPill));
                                        }
                                    }
                                    onWheel: wheel => {
                                        if (!bar.activeMediaPlayer) return;
                                        if (wheel.angleDelta.y > 0 && bar.activeMediaPlayer.canGoPrevious) bar.activeMediaPlayer.previous();
                                        else if (wheel.angleDelta.y < 0 && bar.activeMediaPlayer.canGoNext) bar.activeMediaPlayer.next();
                                    }
                                }
                            }
                        }
                    }

                    Rectangle {
                        visible: bar.activeMediaPlayer !== null
                        width: 1
                        height: 12
                        color: Theme.border
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    // Audio segment (click to open AudioPopup, scroll for volume, right/middle-click mute)
                    Rectangle {
                        height: 22
                        width: audioRow.implicitWidth + 10
                        radius: Math.max(2, Theme.radiusSm - 1)
                        color: audioMouse.containsMouse ? Theme.surfaceHover : "transparent"
                        anchors.verticalCenter: parent.verticalCenter

                        Row {
                            id: audioRow
                            anchors.centerIn: parent
                            spacing: 5
                            Text {
                                text: bar.audioMuted ? "󰖁" : (bar.audioVolume > 50 ? "󰕾" : "󰖀")
                                color: bar.audioMuted ? Theme.danger : Theme.text
                                font.family: Theme.fontFamily
                                font.pixelSize: 17
                                anchors.verticalCenter: parent.verticalCenter
                            }
                            Text {
                                text: bar.audioMuted ? "MUTE" : `${bar.audioVolume}%`
                                color: bar.audioMuted ? Theme.danger : Theme.text
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontSizeSm
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        MouseArea {
                            id: audioMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                            cursorShape: Qt.PointingHandCursor
                            onClicked: mouse => {
                                if (mouse.button === Qt.MiddleButton || mouse.button === Qt.RightButton) {
                                    if (bar.defaultSink && bar.defaultSink.audio) {
                                        bar.defaultSink.audio.muted = !bar.defaultSink.audio.muted;
                                    }
                                } else {
                                    bar.toggleAudioPopup(bar.rightMarginFor(mediaAudioPill));
                                }
                            }
                            onWheel: wheel => {
                                if (!bar.defaultSink || !bar.defaultSink.audio) return;
                                const step = wheel.angleDelta.y > 0 ? 0.05 : -0.05;
                                bar.defaultSink.audio.volume = Math.max(0, Math.min(1.0, (bar.defaultSink.audio.volume || 0) + step));
                            }
                        }
                    }
                }
            }

            // Bluetooth pill
            Rectangle {
                id: btPill
                height: 26
                width: btRow.implicitWidth + 14
                radius: Theme.radiusSm
                color: btMouse.containsMouse ? Theme.surfaceHover : Theme.surface
                border.width: 1
                border.color: bar.bluetoothOpen ? Theme.borderActive : Theme.border
                anchors.verticalCenter: parent.verticalCenter

                readonly property bool btEnabled: Bluetooth.defaultAdapter ? Bluetooth.defaultAdapter.enabled : false

                Row {
                    id: btRow
                    anchors.centerIn: parent
                    spacing: 4
                    Text {
                        text: btPill.btEnabled ? "󰂯" : "󰂲"
                        color: btPill.btEnabled
                            ? (bar.btConnectedCount > 0 ? Theme.ok : Theme.text)
                            : Theme.textDim
                        font.family: Theme.fontFamily
                        font.pixelSize: 17
                        anchors.verticalCenter: parent.verticalCenter
                    }
                    Text {
                        visible: bar.btConnectedCount > 0
                        text: `${bar.btConnectedCount}`
                        color: Theme.ok
                        font.family: Theme.fontFamily
                        font.pixelSize: Theme.fontSizeSm
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: btMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            if (Bluetooth.defaultAdapter) {
                                Bluetooth.defaultAdapter.enabled = !Bluetooth.defaultAdapter.enabled;
                            }
                        } else {
                            bar.toggleBluetoothPopup(bar.rightMarginFor(btPill));
                        }
                    }
                }
            }

            // Keep Awake / Caffeine pill
            Rectangle {
                id: keepAwakePill
                height: 26
                width: keepAwakeRow.implicitWidth + (keepAwakeCtrl.active ? 14 : 12)
                radius: Theme.radiusSm
                color: keepAwakeMouse.containsMouse
                    ? Theme.surfaceHover
                    : (keepAwakeCtrl.active ? Theme.surfaceActive : Theme.surface)
                border.width: 1
                border.color: bar.keepAwakeOpen
                    ? Theme.borderActive
                    : (keepAwakeCtrl.active ? Theme.warn : Theme.border)
                anchors.verticalCenter: parent.verticalCenter

                Row {
                    id: keepAwakeRow
                    anchors.centerIn: parent
                    spacing: 4

                    Text {
                        text: keepAwakeCtrl.active ? "󰅶" : "󰛊"
                        color: keepAwakeCtrl.active ? Theme.warn : Theme.textMuted
                        font.family: Theme.fontFamily
                        font.pixelSize: 17
                        anchors.verticalCenter: parent.verticalCenter
                    }

                    Text {
                        visible: keepAwakeCtrl.active
                        text: keepAwakeCtrl.shortLabel
                        color: Theme.warn
                        font.family: Theme.fontMono
                        font.pixelSize: 12
                        font.bold: true
                        anchors.verticalCenter: parent.verticalCenter
                    }
                }

                MouseArea {
                    id: keepAwakeMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: mouse => {
                        if (mouse.button === Qt.RightButton) {
                            keepAwakeCtrl.toggleIndefinite();
                        } else {
                            bar.toggleKeepAwakePopup(bar.rightMarginFor(keepAwakePill));
                        }
                    }
                }
            }

            PanelIconButton {
                id: powerPill
                glyph: "󰐥"
                selected: bar.powerOpen
                onClicked: bar.togglePowerPopup(bar.rightMarginFor(powerPill))
            }
        }
    }
}
