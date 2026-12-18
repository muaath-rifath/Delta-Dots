pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland as Wayland

Singleton {
    id: root

    property bool active: false

    function toggle() {
        active = !active;
    }

    // Compositor-level idle inhibitor: stops idle notifications so the
    // screen never dims, blanks or locks because of inactivity.
    // This uses Quickshell's native Wayland inhibitor so it is released
    // automatically if the shell exits or crashes.
    Wayland.IdleInhibitor {
        id: idleInhibitor
        enabled: root.active

        window: PanelWindow {
            implicitWidth: 0
            implicitHeight: 0
            color: "transparent"

            anchors {
                right: true
                bottom: true
            }

            mask: Region {
                item: null
            }
        }
    }

    // systemd/logind idle inhibitor: prevents IdleAction (lock or suspend)
    // from acting behind the compositor's back. Manual lock still works.
    // The inner shell exits when either systemd-inhibit or Quickshell
    // disappears, so an inhibitor can never outlive the shell.
    property var systemInhibitor: Process {
        id: systemInhibitor

        running: false
        command: ["systemd-inhibit", "--what=idle", "--who=Delta Dots", "--why=Screen Awake is enabled", "--mode=block", "sh", "-c", "p=$PPID; qp=$(ps -o ppid= -p $p | tr -d ' '); while kill -0 $p 2>/dev/null && kill -0 $qp 2>/dev/null; do sleep 2; done"]

        onExited: code => {
            if (code !== 0 && root.active) {
                console.warn("ScreenAwakeService: systemd-inhibit exited with code " + code);
            }
        }
    }

    onActiveChanged: {
        systemInhibitor.running = active;

        if (StateService.initialized) {
            StateService.set("screenAwake", active);
        }
    }

    Connections {
        target: StateService

        function onStateLoaded() {
            root.active = StateService.get("screenAwake", false);
        }
    }

    Timer {
        interval: 500
        running: true
        repeat: false
        onTriggered: {
            if (StateService.initialized) {
                root.active = StateService.get("screenAwake", false);
            }
        }
    }
}
