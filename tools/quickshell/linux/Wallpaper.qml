pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

Scope {
    id: root

    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string wallpaperDir: homeDir + "/Pictures/Wallpapers"
    readonly property string stateLink: homeDir + "/.local/state/wallpaper/current"
    readonly property string sharedGreeterWall: "/var/cache/quickshell-wallpaper/current"

    property string currentPath: ""
    property var wallpapers: []
    property string _pendingAction: ""

    function fileUrl(path) {
        if (!path || path.length === 0) return "";
        return "file://" + path.split("/").map(encodeURIComponent).join("/");
    }

    function refreshList() {
        if (listProc.running) return;
        listProc.running = true;
    }

    function setWallpaper(path) {
        const target = (path || "").trim();
        if (target.length === 0) return;
        setProc.exec([
            "sh", "-c",
            'abs=$(readlink -f -- "$2") && [ -f "$abs" ] || exit 1; mkdir -p "$(dirname "$1")" && ln -sfn "$abs" "$1"; if [ -d "$(dirname "$3")" ] && [ -w "$(dirname "$3")" ]; then cp -f -- "$abs" "$3.tmp" && chmod 0644 "$3.tmp" && mv -f -- "$3.tmp" "$3"; fi; printf "%s" "$abs"',
            "--", root.stateLink, target, root.sharedGreeterWall
        ]);
    }

    function clearWallpaper() {
        Quickshell.execDetached(["rm", "-f", root.stateLink, root.sharedGreeterWall]);
        root.currentPath = "";
    }

    function nextWallpaper() {
        root._pendingAction = "next";
        if (!listProc.running) listProc.running = true;
    }

    function previousWallpaper() {
        root._pendingAction = "previous";
        if (!listProc.running) listProc.running = true;
    }

    function randomWallpaper() {
        root._pendingAction = "random";
        if (!listProc.running) listProc.running = true;
    }

    Process {
        id: initProc
        running: true
        command: ["sh", "-c", '[ -f "$1" ] && readlink -f -- "$1" || true', "--", root.stateLink]
        stdout: StdioCollector {
            onStreamFinished: {
                const resolved = this.text.trim();
                if (resolved.length > 0) root.currentPath = resolved;
            }
        }
    }

    Process {
        id: setProc
        stdout: StdioCollector {
            onStreamFinished: {
                const resolved = this.text.trim();
                if (resolved.length > 0) root.currentPath = resolved;
            }
        }
    }

    Process {
        id: listProc
        command: [
            "sh", "-c",
            '[ -d "$1" ] || exit 0; find "$1" -type f \\( -iname "*.png" -o -iname "*.jpg" -o -iname "*.jpeg" -o -iname "*.webp" -o -iname "*.bmp" -o -iname "*.avif" \\) | LC_ALL=C sort',
            "--", root.wallpaperDir
        ]
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = this.text.split("\n").filter(l => l.length > 0);
                root.wallpapers = lines;
                const action = root._pendingAction;
                root._pendingAction = "";
                if (lines.length === 0 || action.length === 0) return;
                if (action === "next") {
                    const idx = lines.indexOf(root.currentPath);
                    root.setWallpaper(lines[(idx + 1) % lines.length]);
                } else if (action === "previous") {
                    const idx = lines.indexOf(root.currentPath);
                    const prev = idx <= 0 ? lines.length - 1 : idx - 1;
                    root.setWallpaper(lines[prev]);
                } else if (action === "random") {
                    const candidates = lines.length > 1 ? lines.filter(p => p !== root.currentPath) : lines;
                    root.setWallpaper(candidates[Math.floor(Math.random() * candidates.length)]);
                }
            }
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            id: win
            required property var modelData
            screen: modelData

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            color: Theme.bg
            WlrLayershell.layer: WlrLayer.Background
            WlrLayershell.namespace: "quickshell-wallpaper"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            exclusionMode: ExclusionMode.Ignore

            property bool showA: true
            property string sourceA: ""
            property string sourceB: ""

            function loadSource(url) {
                if (url.length === 0) {
                    win.sourceA = "";
                    win.sourceB = "";
                    return;
                }
                if (win.showA) {
                    if (win.sourceA === url) return;
                    win.sourceB = url;
                    if (imgB.status === Image.Ready) win.showA = false;
                } else {
                    if (win.sourceB === url) return;
                    win.sourceA = url;
                    if (imgA.status === Image.Ready) win.showA = true;
                }
            }

            Component.onCompleted: loadSource(root.fileUrl(root.currentPath))

            Connections {
                target: root
                function onCurrentPathChanged() {
                    win.loadSource(root.fileUrl(root.currentPath));
                }
            }

            Image {
                id: imgA
                anchors.fill: parent
                source: win.sourceA
                asynchronous: true
                cache: false
                fillMode: Image.PreserveAspectCrop
                smooth: true
                opacity: (win.showA && win.sourceA.length > 0 && status === Image.Ready) ? 1 : 0
                onStatusChanged: {
                    if (status === Image.Ready && !win.showA && win.sourceA === root.fileUrl(root.currentPath)) {
                        win.showA = true;
                    }
                }
                Behavior on opacity {
                    NumberAnimation { duration: 300; easing.type: Easing.InOutQuad }
                }
            }

            Image {
                id: imgB
                anchors.fill: parent
                source: win.sourceB
                asynchronous: true
                cache: false
                fillMode: Image.PreserveAspectCrop
                smooth: true
                opacity: (!win.showA && win.sourceB.length > 0 && status === Image.Ready) ? 1 : 0
                onStatusChanged: {
                    if (status === Image.Ready && win.showA && win.sourceB === root.fileUrl(root.currentPath)) {
                        win.showA = false;
                    }
                }
                Behavior on opacity {
                    NumberAnimation { duration: 300; easing.type: Easing.InOutQuad }
                }
            }
        }
    }
}
