#!/usr/bin/env python3
"""One-shot BlueZ pairing helper with a temporary auto-confirm Agent1."""

import sys
import gi

gi.require_version("Gio", "2.0")
from gi.repository import Gio, GLib

AGENT_PATH = "/org/ambxst/bt_pair_agent"

AGENT_XML = """
<node>
  <interface name="org.bluez.Agent1">
    <method name="Release"/>
    <method name="RequestPinCode">
      <arg type="o" name="device" direction="in"/>
      <arg type="s" name="pincode" direction="out"/>
    </method>
    <method name="DisplayPinCode">
      <arg type="o" name="device" direction="in"/>
      <arg type="s" name="pincode" direction="in"/>
    </method>
    <method name="RequestPasskey">
      <arg type="o" name="device" direction="in"/>
      <arg type="u" name="passkey" direction="out"/>
    </method>
    <method name="DisplayPasskey">
      <arg type="o" name="device" direction="in"/>
      <arg type="u" name="passkey" direction="in"/>
      <arg type="q" name="entered" direction="in"/>
    </method>
    <method name="RequestConfirmation">
      <arg type="o" name="device" direction="in"/>
      <arg type="u" name="passkey" direction="in"/>
    </method>
    <method name="RequestAuthorization">
      <arg type="o" name="device" direction="in"/>
    </method>
    <method name="AuthorizeService">
      <arg type="o" name="device" direction="in"/>
      <arg type="s" name="uuid" direction="in"/>
    </method>
    <method name="Cancel"/>
  </interface>
</node>
"""


def main() -> int:
    if len(sys.argv) < 2:
        print("Usage: bt_pair.py <MAC_ADDRESS> [ADAPTER_IFACE]", file=sys.stderr)
        return 2

    address = sys.argv[1].strip().upper()
    iface = (sys.argv[2].strip() if len(sys.argv) > 2 and sys.argv[2].strip() else "hci0")
    dev_path = f"/org/bluez/{iface}/dev_{address.replace(':', '_')}"

    bus = Gio.bus_get_sync(Gio.BusType.SYSTEM, None)

    # Return immediately if already paired
    try:
        paired_var = bus.call_sync(
            "org.bluez",
            dev_path,
            "org.freedesktop.DBus.Properties",
            "Get",
            GLib.Variant("(ss)", ("org.bluez.Device1", "Paired")),
            GLib.VariantType("(v)"),
            Gio.DBusCallFlags.NONE,
            3000,
            None,
        )
        if paired_var.unpack()[0]:
            return 0
    except GLib.Error as err:
        print(f"Device not ready: {err.message}", file=sys.stderr)
        return 1

    def on_method_call(connection, sender, object_path, interface_name, method_name, parameters, invocation):
        if method_name == "RequestPinCode":
            invocation.return_value(GLib.Variant("(s)", ("0000",)))
        elif method_name == "RequestPasskey":
            invocation.return_value(GLib.Variant("(u)", (0,)))
        else:
            invocation.return_value(None)

    node_info = Gio.DBusNodeInfo.new_for_xml(AGENT_XML)
    reg_id = bus.register_object(AGENT_PATH, node_info.interfaces[0], on_method_call, None, None)
    agent_registered = False

    try:
        bus.call_sync(
            "org.bluez",
            "/org/bluez",
            "org.bluez.AgentManager1",
            "RegisterAgent",
            GLib.Variant("(os)", (AGENT_PATH, "DisplayYesNo")),
            None,
            Gio.DBusCallFlags.NONE,
            5000,
            None,
        )
        agent_registered = True
        try:
            bus.call_sync(
                "org.bluez",
                "/org/bluez",
                "org.bluez.AgentManager1",
                "RequestDefaultAgent",
                GLib.Variant("(o)", (AGENT_PATH,)),
                None,
                Gio.DBusCallFlags.NONE,
                5000,
                None,
            )
        except GLib.Error:
            pass

        loop = GLib.MainLoop()
        result = {"code": 0, "error": ""}

        def on_pair_done(source, res):
            try:
                source.call_finish(res)
                result["code"] = 0
            except GLib.Error as err:
                msg = err.message or str(err)
                if "AlreadyExists" in msg or "Already Exists" in msg:
                    result["code"] = 0
                else:
                    result["code"] = 1
                    result["error"] = msg
            finally:
                loop.quit()

        bus.call(
            "org.bluez",
            dev_path,
            "org.bluez.Device1",
            "Pair",
            None,
            None,
            Gio.DBusCallFlags.NONE,
            25000,
            None,
            on_pair_done,
        )
        loop.run()

        if result["error"]:
            print(result["error"], file=sys.stderr)
        return result["code"]
    finally:
        if agent_registered:
            try:
                bus.call_sync(
                    "org.bluez",
                    "/org/bluez",
                    "org.bluez.AgentManager1",
                    "UnregisterAgent",
                    GLib.Variant("(o)", (AGENT_PATH,)),
                    None,
                    Gio.DBusCallFlags.NONE,
                    3000,
                    None,
                )
            except GLib.Error:
                pass
        bus.unregister_object(reg_id)


if __name__ == "__main__":
    sys.exit(main())
