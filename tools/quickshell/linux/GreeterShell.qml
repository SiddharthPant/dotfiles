pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Greetd

ShellRoot {
    id: root

    readonly property string sharedWallpaper: "/var/cache/quickshell-wallpaper/current"
    readonly property var sessionCommand: ["start-hyprland"]

    property string wallpaperUrl: ""
    property string username: "sid"
    property bool busy: false
    property bool failed: false
    property string statusText: ""
    property string _pendingPassword: ""

    function fileUrl(path) {
        if (!path || path.length === 0) return "";
        return "file://" + path.split("/").map(encodeURIComponent).join("/");
    }

    function submitCredentials(user, password) {
        if (root.busy || user.length === 0) return;
        root.username = user;
        root.busy = true;
        root.failed = false;
        root.statusText = "";
        root._pendingPassword = password;

        if (Greetd.state !== GreetdState.Inactive) {
            Greetd.cancelSession();
        }
        Greetd.createSession(user);
    }

    Process {
        id: wallProc
        running: true
        command: ["sh", "-c", '[ -r "$1" ] && readlink -f -- "$1" || true', "--", root.sharedWallpaper]
        stdout: StdioCollector {
            onStreamFinished: {
                const resolved = this.text.trim();
                if (resolved.length > 0) root.wallpaperUrl = root.fileUrl(resolved);
            }
        }
    }

    Connections {
        target: Greetd

        function onAuthMessage(message, error, responseRequired, echoResponse) {
            if (responseRequired) {
                if (root._pendingPassword.length > 0) {
                    const pw = root._pendingPassword;
                    root._pendingPassword = "";
                    Greetd.respond(pw);
                } else {
                    root.busy = false;
                    root.statusText = message || "Password required";
                }
            } else if (message && message.length > 0) {
                root.statusText = message;
            }
        }

        function onReadyToLaunch() {
            root._pendingPassword = "";
            Greetd.launch(root.sessionCommand, [], true);
        }

        function onLaunched() {
            Qt.quit();
        }

        function onAuthFailure(message) {
            root._pendingPassword = "";
            Greetd.cancelSession();
            root.busy = false;
            root.failed = true;
            root.statusText = message && message.length > 0 ? message : "Incorrect password";
        }

        function onError(err) {
            root._pendingPassword = "";
            Greetd.cancelSession();
            root.busy = false;
            root.failed = true;
            root.statusText = err && err.length > 0 ? err : "Authentication error";
        }
    }

    Variants {
        model: Quickshell.screens

        PanelWindow {
            required property var modelData
            screen: modelData

            anchors {
                top: true
                bottom: true
                left: true
                right: true
            }

            color: Theme.bg
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "quickshell-greeter"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
            exclusionMode: ExclusionMode.Ignore

            AuthScreen {
                id: authScreen
                anchors.fill: parent
                wallpaperUrl: root.wallpaperUrl
                username: root.username
                allowUsernameEdit: true
                showPowerActions: true
                busy: root.busy
                failed: root.failed
                statusText: root.statusText

                onSubmitted: (user, password) => root.submitCredentials(user, password)

                Connections {
                    target: root
                    function onFailedChanged() {
                        if (root.failed) authScreen.clearAndFocus();
                    }
                }
            }
        }
    }
}
