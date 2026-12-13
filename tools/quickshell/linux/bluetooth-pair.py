"""Pair one device and connect its profiles, even while the pairing link is up."""

import sys
import time

import dbus
import dbus.service
import gi
from dbus.mainloop.glib import DBusGMainLoop
from gi.repository import Gio, GLib


AGENT = "org.bluez.Agent1"
DEVICE = "org.bluez.Device1"
PROPERTIES = "org.freedesktop.DBus.Properties"


class PairingAgent(dbus.service.Object):
    """Handle only the device selected in the popup."""

    def __init__(self, bus, target):
        super().__init__(bus, "/quickshell/agent")
        self.target = target
        self.prompt = None

    @dbus.service.method(AGENT, in_signature="o", out_signature="")
    def RequestAuthorization(self, device):
        if device != self.target:
            raise dbus.DBusException("Unexpected device", name="org.bluez.Error.Rejected")

    @dbus.service.method(AGENT, in_signature="os", out_signature="")
    def AuthorizeService(self, device, uuid):
        self.RequestAuthorization(device)

    def show_code(self, device, message, buttons, callback=None):
        self.RequestAuthorization(device)
        self.Cancel()
        gi.require_version("Gtk", "4.0")
        from gi.repository import Gtk

        address = device.split("/dev_")[-1].replace("_", ":")
        dialog = Gtk.AlertDialog(message=message, detail=f"Bluetooth device {address}",
                                 buttons=buttons, cancel_button=0, default_button=0)
        self.prompt = Gio.Cancellable()
        dialog.choose(None, self.prompt, callback)

    @dbus.service.method(AGENT, in_signature="ou", out_signature="", async_callbacks=("accept", "reject"))
    def RequestConfirmation(self, device, passkey, accept, reject):
        def answer(dialog, result):
            try:
                if dialog.choose_finish(result) == 1:
                    accept()
                    return
            except GLib.Error:
                pass
            reject(dbus.DBusException("Code not confirmed", name="org.bluez.Error.Rejected"))

        self.show_code(device, f"Does the device show {passkey:06d}?", ["Cancel", "Pair"], answer)

    @dbus.service.method(AGENT, in_signature="os", out_signature="")
    def DisplayPinCode(self, device, pincode):
        self.show_code(device, f"Enter {pincode} on the device", ["Close"])

    @dbus.service.method(AGENT, in_signature="ouq", out_signature="")
    def DisplayPasskey(self, device, passkey, entered):
        if not entered:
            self.DisplayPinCode(device, f"{passkey:06d}")

    @dbus.service.method(AGENT, in_signature="", out_signature="")
    def Cancel(self):
        if self.prompt:
            self.prompt.cancel()
            self.prompt = None

    @dbus.service.method(AGENT, in_signature="", out_signature="")
    def Release(self):
        self.Cancel()


def pair(bus, target, device, adapter):
    # Reuse an existing desktop agent when available. Otherwise BlueZ makes
    # the adapter bondable for the lifetime of this temporary registration.
    if adapter.Get("org.bluez.Adapter1", "Pairable"):
        device.Pair(timeout=60)
        return

    agent = PairingAgent(bus, target)
    manager = dbus.Interface(bus.get_object("org.bluez", "/org/bluez"), "org.bluez.AgentManager1")
    manager.RegisterAgent(agent.__dbus_object_path__, "DisplayYesNo")
    try:
        deadline = time.monotonic() + 3
        while not adapter.Get("org.bluez.Adapter1", "Pairable"):
            if time.monotonic() >= deadline:
                raise RuntimeError("Adapter did not become pairable")
            time.sleep(0.05)

        loop = GLib.MainLoop()
        failure = None

        def failed(error):
            nonlocal failure
            failure = error
            loop.quit()

        device.Pair(reply_handler=loop.quit, error_handler=failed, timeout=60)
        loop.run()
        if failure:
            raise failure
    finally:
        agent.Cancel()
        manager.UnregisterAgent(agent.__dbus_object_path__)


def main(target):
    DBusGMainLoop(set_as_default=True)
    bus = dbus.SystemBus()
    obj = bus.get_object("org.bluez", target)
    device = dbus.Interface(obj, DEVICE)
    props = dbus.Interface(obj, PROPERTIES)
    if not props.Get(DEVICE, "Paired"):
        adapter = bus.get_object("org.bluez", props.Get(DEVICE, "Adapter"))
        pair(bus, target, device, dbus.Interface(adapter, PROPERTIES))
        if props.Get(DEVICE, "Bonded"):
            props.Set(DEVICE, "Trusted", dbus.Boolean(True))

    # Quickshell's connect() skips the call if Pair already brought up the link.
    print("connecting", flush=True)
    deadline = time.monotonic() + 3
    while True:
        try:
            device.Connect(timeout=30)
            break
        except dbus.DBusException as error:
            if error.get_dbus_name() == "org.bluez.Error.AlreadyConnected":
                break
            if error.get_dbus_name() != "org.bluez.Error.InProgress" or time.monotonic() >= deadline:
                raise
            time.sleep(0.3)
    if not props.Get(DEVICE, "Connected"):
        raise RuntimeError("Device disconnected during setup")


if __name__ == "__main__":
    try:
        main(sys.argv[1])
    except (dbus.DBusException, RuntimeError) as error:
        sys.exit(str(error))
