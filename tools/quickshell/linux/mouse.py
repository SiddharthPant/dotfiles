"""Read OpenRazer over one session bus connection and return confirmed settings."""

import json
import sys

import dbus


def serve(bus, requests):
    previous, battery = None, -1
    for request in requests:
        try:
            devices = bus.call_blocking("org.razer", "/org/razer", "razer.devices",
                                        "getDevices", "", [], timeout=2)
        except dbus.DBusException:
            devices = []
        for serial in devices:
            path = f"/org/razer/device/{serial}"

            def call(interface, method, *args, default=None):
                try:
                    return bus.call_blocking("org.razer", path, "razer.device." + interface,
                                             method, "q" * len(args), args, timeout=2)
                except dbus.DBusException:
                    return default  # Capabilities vary by model and connection mode.

            if call("misc", "getDeviceType") != "mouse":
                continue
            if serial != previous:
                previous, battery = serial, -1
            else:
                match request.split():
                    case ["dpi", value]:
                        call("dpi", "setDPI", int(value), int(value))
                    case ["rate", value]:
                        call("misc", "setPollRate", int(value))

            level = call("power", "getBattery", default=-1)
            if level > 0:  # Sleeping mice can report zero.
                battery = round(level)
            stages = call("dpi", "getDPIStages", default=(0, []))[1]
            yield dict(name=call("misc", "getDeviceName"), battery=battery,
                       charging=bool(call("power", "isCharging")), stages=[x for x, y in stages],
                       dpi=(call("dpi", "getDPI") or [0])[0], rate=call("misc", "getPollRate"),
                       rates=call("misc", "getSupportedPollRates"))
            break
        else:
            previous = None
            yield {}


if __name__ == "__main__":
    for reading in serve(dbus.SessionBus(), sys.stdin):
        print(json.dumps(reading), flush=True)
