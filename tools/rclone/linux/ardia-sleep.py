"""Requires python-dbus and python-gobject. Leave the FUSE server running."""
import os
from pathlib import Path
import subprocess
import sys

import dbus
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import GLib

STATE = Path(os.environ["XDG_RUNTIME_DIR"]) / "ardia-sleep.scope"


def browser_scope():
    # Other Electron apps also use org.chromium.Chromium. Verify the launcher PID.
    for pid in subprocess.run(["pgrep", "-x", "ardia"], capture_output=True,
                              text=True).stdout.split():
        proc = Path("/proc") / pid
        try:
            if os.readlink(proc / "exe").removesuffix(" (deleted)") != "/usr/lib/ardia/ardia":
                continue
            group = (proc / "cgroup").read_text().strip().removeprefix("0::")
            unit = Path(group).name
            if unit.startswith("app-") and unit.endswith(f"-{pid}.scope"):
                if (Path("/sys/fs/cgroup" + group) / "cgroup.freeze").read_text().strip() == "0":
                    return unit
        except OSError:
            continue
    return None


def freeze():
    unit = browser_scope()
    if unit:
        STATE.write_text(unit)
        subprocess.run(["systemctl", "--user", "freeze", unit], timeout=4, check=True)
        print("Paused", unit)
    else:
        print("No running dedicated Ardia scope to pause")


def thaw():
    if STATE.exists():
        unit = STATE.read_text()
        subprocess.run(["systemctl", "--user", "thaw", unit], timeout=5, check=True)
        STATE.unlink()
        print("Resumed", unit)


def main():
    DBusGMainLoop(set_as_default=True)
    bus = dbus.SystemBus()
    manager = dbus.Interface(bus.get_object("org.freedesktop.login1",
                             "/org/freedesktop/login1"), "org.freedesktop.login1.Manager")

    def inhibit():
        return manager.Inhibit("sleep", "Ardia", "Pause browser before FUSE freezes", "delay").take()

    def prepare(sleeping):
        nonlocal lock
        if sleeping and lock is not None:
            try:
                freeze()
            except Exception as error:
                print("Pause incomplete:", error)
            finally:
                os.close(lock)
                lock = None
        elif not sleeping:
            try:
                thaw()
                if lock is None:
                    lock = inhibit()
            except Exception as error:
                print("Recovery failed:", error)
                loop.quit()

    loop = GLib.MainLoop()
    manager.connect_to_signal("PrepareForSleep", prepare)
    lock = inhibit()
    loop.run()
    return 1


if __name__ == "__main__":
    if sys.argv[1:] == ["thaw"]:
        thaw()
    else:
        sys.exit(main())
