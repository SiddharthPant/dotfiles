import QtQuick
import Quickshell
import Quickshell.Io

Item {
    id: root
    visible: false

    function pick() {
        if (pickerProc.running) return;
        delayTimer.restart();
    }

    // Let the launcher backdrop and focus grab clear before hyprpicker freezes the screen.
    Timer {
        id: delayTimer
        interval: 150
        onTriggered: pickerProc.running = true
    }

    Process {
        id: pickerProc
        command: ["hyprpicker", "-a", "-b"]
        stdout: StdioCollector {
            onStreamFinished: {
                const hex = this.text.trim();
                if (!/^#[0-9a-fA-F]{6}$/.test(hex)) return;
                Quickshell.execDetached([
                    "notify-send",
                    "-a", "Color Picker",
                    "-t", "3000",
                    "-h", "string:x-quickshell-color:" + hex,
                    "Color Copied",
                    hex
                ]);
            }
        }
    }
}
