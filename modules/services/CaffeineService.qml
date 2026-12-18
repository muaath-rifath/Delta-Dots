pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property bool inhibit: false

    // Caffeine only prevents the system from suspending. It intentionally
    // does not touch screen dimming, blanking or locking; use
    // ScreenAwakeService for that.
    // The inner shell exits when either systemd-inhibit or Quickshell
    // disappears, so an inhibitor can never outlive the shell.
    property var suspendInhibitor: Process {
        id: suspendInhibitor

        running: false
        command: ["systemd-inhibit", "--what=sleep", "--who=Delta Dots", "--why=Caffeine mode is enabled", "--mode=block", "sh", "-c", "p=$PPID; qp=$(ps -o ppid= -p $p | tr -d ' '); while kill -0 $p 2>/dev/null && kill -0 $qp 2>/dev/null; do sleep 2; done"]

        onExited: code => {
            if (code !== 0 && root.inhibit) {
                console.warn("CaffeineService: systemd-inhibit exited with code " + code);
            }
        }
    }

    function toggleInhibit() {
        inhibit = !inhibit;
    }

    onInhibitChanged: {
        suspendInhibitor.running = inhibit;

        if (StateService.initialized) {
            StateService.set("caffeine", inhibit);
        }
    }

    Connections {
        target: StateService

        function onStateLoaded() {
            root.inhibit = StateService.get("caffeine", false);
        }
    }

    Timer {
        interval: 500
        running: true
        repeat: false
        onTriggered: {
            if (StateService.initialized) {
                root.inhibit = StateService.get("caffeine", false);
            }
        }
    }
}
