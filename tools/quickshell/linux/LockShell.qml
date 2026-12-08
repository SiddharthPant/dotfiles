pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Services.Pam

ShellRoot {
    id: root

    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string stateLink: homeDir + "/.local/state/wallpaper/current"
    readonly property string currentUser: Quickshell.env("USER") || "sid"

    property string wallpaperUrl: ""
    property bool busy: false
    property bool failed: false
    property string statusText: ""
    property string _pendingPassword: ""

    signal resumeFocusRequested()

    Timer {
        id: resumeFocusQuick
        interval: 150
        onTriggered: root.resumeFocusRequested()
    }

    Timer {
        id: resumeFocusDelayed
        interval: 650
        onTriggered: root.resumeFocusRequested()
    }

    Process {
        id: sleepMonitor
        running: true
        command: [
            "gdbus", "monitor", "--system",
            "--dest", "org.freedesktop.login1",
            "--object-path", "/org/freedesktop/login1"
        ]
        stdout: SplitParser {
            onRead: line => {
                if (line.indexOf("PrepareForSleep") !== -1 && line.indexOf("false") !== -1) {
                    resumeFocusQuick.restart();
                    resumeFocusDelayed.restart();
                }
            }
        }
    }

    function fileUrl(path) {
        if (!path || path.length === 0) return "";
        return "file://" + path.split("/").map(encodeURIComponent).join("/");
    }

    function submitPassword(password) {
        if (root.busy) return;
        root.busy = true;
        root.failed = false;
        root.statusText = "";
        root._pendingPassword = password;
        if (pam.active) {
            pam.abort();
        }
        if (!pam.start()) {
            root._pendingPassword = "";
            root.busy = false;
            root.failed = true;
            root.statusText = "Failed to start PAM session";
        }
    }

    Timer {
        id: quitTimer
        interval: 150
        onTriggered: Qt.quit()
    }

    Process {
        id: wallProc
        running: true
        command: ["sh", "-c", '[ -f "$1" ] && readlink -f -- "$1" || true', "--", root.stateLink]
        stdout: StdioCollector {
            onStreamFinished: {
                const resolved = this.text.trim();
                if (resolved.length > 0) root.wallpaperUrl = root.fileUrl(resolved);
            }
        }
    }

    PamContext {
        id: pam
        config: "login"
        user: root.currentUser

        onPamMessage: {
            if (pam.responseRequired && root._pendingPassword.length > 0) {
                const pw = root._pendingPassword;
                root._pendingPassword = "";
                pam.respond(pw);
            } else if (pam.message.length > 0 && pam.messageIsError) {
                root.statusText = pam.message;
            }
        }

        onCompleted: result => {
            root._pendingPassword = "";
            if (result === PamResult.Success) {
                sessionLock.locked = false;
                quitTimer.start();
            } else {
                root.busy = false;
                root.failed = true;
                root.statusText = result === PamResult.MaxTries
                    ? "Too many attempts"
                    : "Incorrect password";
            }
        }

        onError: err => {
            root._pendingPassword = "";
            root.busy = false;
            root.failed = true;
            root.statusText = "PAM error: " + PamError.toString(err);
        }
    }

    WlSessionLock {
        id: sessionLock
        locked: true

        WlSessionLockSurface {
            color: Theme.bg

            AuthScreen {
                id: authScreen
                anchors.fill: parent
                wallpaperUrl: root.wallpaperUrl
                username: root.currentUser
                allowUsernameEdit: false
                showPowerActions: false
                busy: root.busy
                failed: root.failed
                statusText: root.statusText

                onSubmitted: (user, password) => root.submitPassword(password)

                Connections {
                    target: root
                    function onFailedChanged() {
                        if (root.failed) authScreen.clearAndFocus();
                    }
                    function onResumeFocusRequested() {
                        authScreen.ensureFocus();
                    }
                }
            }
        }
    }
}
