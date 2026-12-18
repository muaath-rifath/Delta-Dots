pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io

QtObject {
    id: root

    property string address: ""
    property string name: "Unknown"
    property string alias: ""
    property string icon: "bluetooth"
    property bool paired: false
    property bool connected: false
    property bool trusted: false
    property bool blocked: false
    property int battery: -1
    property bool batteryAvailable: battery >= 0
    property bool connecting: false
    property bool stoppingConnection: false
    property string _connectPhase: ""
    property var _cancelPromise: null
    property string lastError: ""
    property string devClass: ""
    property string modalias: ""
    property string rssi: ""
    property string addressType: "public"
    property var uuidsList: []
    property string uuidsString: ""
    property var supportedCodecs: []
    property string activeCodec: ""
    property string pendingCodec: ""
    property string previousCodec: ""
    readonly property bool isSwitchingCodec: pendingCodec !== ""
    property bool _hasInitialInfo: false
    property bool _pendingDefaultSinkSwitch: false
    property int _defaultSinkAttempts: 0

    // Device capability and profile detection
    readonly property bool supportsFileTransfer: {
        const u = (root.uuidsString || "").toLowerCase();
        const ic = (root.icon || "").toLowerCase();
        if (u.includes("1105") || u.includes("obex") || u.includes("1106") || u.includes("file transfer")) {
            return true;
        }
        if (ic.includes("phone") || ic.includes("computer")) {
            return true;
        }
        return false;
    }

    readonly property bool isAudioDevice: {
        const u = (root.uuidsString || "").toLowerCase();
        const ic = (root.icon || "").toLowerCase();
        if (ic.includes("audio") || ic.includes("headset") || ic.includes("headphones")) return true;
        if (u.includes("110b") || u.includes("audio sink") || u.includes("110d") || u.includes("a2dp") || u.includes("111e") || u.includes("handsfree")) return true;
        return false;
    }

    readonly property bool isInputDevice: {
        const u = (root.uuidsString || "").toLowerCase();
        const ic = (root.icon || "").toLowerCase();
        if (ic.includes("input") || ic.includes("gamepad") || ic.includes("mouse") || ic.includes("keyboard")) return true;
        if (u.includes("1124") || u.includes("human interface")) return true;
        return false;
    }

    readonly property string deviceCategory: {
        const ic = (root.icon || "").toLowerCase();
        if (ic.includes("phone")) return "phone";
        if (root.isAudioDevice) return "audio";
        if (root.isInputDevice) return "input";
        if (ic.includes("computer")) return "computer";
        return "other";
    }

    readonly property string displayName: alias || name || address

    signal infoUpdated()

    onPairedChanged: {
        if (paired && root._hasInitialInfo) BluetoothService.rememberPairing(root.address);
    }

    onConnectedChanged: {
        if (!connected) {
            root._pendingDefaultSinkSwitch = false;
            defaultSinkTimer.stop();
            root.rollbackCodec();
            if (root.supportedCodecs.length > 0) {
                root.supportedCodecs = [];
            }
            if (root.activeCodec !== "") {
                root.activeCodec = "";
            }
        } else {
            root.lastError = "";
            root.updateCodecs();
            if (root._hasInitialInfo) {
                root.scheduleDefaultAudioSinkSwitch();
            }
        }
    }

    property Timer defaultSinkTimer: Timer {
        interval: 350
        repeat: false
        onTriggered: root.ensureDefaultAudioSink()
    }

    function scheduleDefaultAudioSinkSwitch() {
        if (!root.connected) return;
        root._pendingDefaultSinkSwitch = true;
        root._defaultSinkAttempts = 0;
        defaultSinkTimer.restart();
    }

    function ensureDefaultAudioSink() {
        if (!root.connected || !root._pendingDefaultSinkSwitch) {
            return;
        }
        const expectedPrefix = "bluez_output." + root.address.replace(/:/g, "_");
        BluetoothService.runAsync(["pactl", "--format=json", "list", "sinks"]).then(output => {
            if (!root.connected || !root._pendingDefaultSinkSwitch) return;
            try {
                const sinks = JSON.parse(output);
                let btSink = null;
                for (let i = 0; i < sinks.length; i++) {
                    const s = sinks[i];
                    if (s && ((s.name && s.name.startsWith(expectedPrefix)) || s.properties?.["api.bluez5.address"] === root.address)) {
                        btSink = s;
                        break;
                    }
                }
                if (btSink && btSink.name) {
                    root._pendingDefaultSinkSwitch = false;
                    BluetoothService.runAsync(["pactl", "set-default-sink", btSink.name]).catch(e => {
                        console.warn(`Failed to set default sink to ${btSink.name}: ${e}`);
                    });
                    return;
                }
            } catch (e) {
                console.error("Failed to parse PipeWire sinks:", e);
            }
            if (root._defaultSinkAttempts < 8) {
                root._defaultSinkAttempts += 1;
                defaultSinkTimer.restart();
            } else {
                root._pendingDefaultSinkSwitch = false;
            }
        }).catch(e => {
            if (root._defaultSinkAttempts < 8) {
                root._defaultSinkAttempts += 1;
                defaultSinkTimer.restart();
            } else {
                root._pendingDefaultSinkSwitch = false;
            }
        });
    }

    // Timers for optimistic codec switching, verification and watchdog rollback
    property Timer codecWatchdogTimer: Timer {
        interval: 3500
        repeat: false
        onTriggered: {
            console.warn(`Codec switch timed out for ${root.address}, rolling back to ${root.previousCodec}`);
            root.rollbackCodec();
        }
    }

    property Timer codecVerifyTimer: Timer {
        interval: 150
        repeat: false
        onTriggered: root.verifyAndFinalizeCodec()
    }

    property Timer codecRetryTimer: Timer {
        interval: 250
        repeat: false
        onTriggered: root.verifyAndFinalizeCodec()
    }

    property Timer connectWatchdogTimer: Timer {
        // Pairing and a bounded connection attempt can take over a minute.
        interval: 100000
        repeat: false
        onTriggered: {
            if (root.connecting) {
                console.warn(`Connection timed out for ${root.displayName} (${root.address})`);
                root.lastError = "Connection timed out";
                root.connecting = false;
                root.updateInfo();
            }
        }
    }

    function isTransientConnectError(err): bool {
        const msg = String(err || "").toLowerCase();
        return msg.includes("host is down") ||
               msg.includes("page-timeout") ||
               msg.includes("page timeout") ||
               msg.includes("software caused connection abort") ||
               msg.includes("resource temporarily unavailable") ||
               msg.includes("br-connection-create-socket") ||
               msg.includes("inprogress") ||
               msg.includes("input/output error") ||
               msg.includes("did not receive a reply");
    }

    function formatConnectError(err): string {
        const raw = String(err || "").trim();
        const lower = raw.toLowerCase();
        if (lower.includes("host is down") || lower.includes("page-timeout") || lower.includes("page timeout")) {
            return "Device unreachable or asleep";
        }
        if (lower.includes("authentication") || lower.includes("pairing") || lower.includes("rejected")) {
            return "Pairing failed — check pairing mode";
        }
        if (lower.includes("software caused connection abort") || lower.includes("br-connection-create-socket")) {
            return "Connection dropped — try again";
        }
        if (lower.includes("notready") || lower.includes("not ready")) {
            return "Bluetooth adapter not ready";
        }
        if (lower.includes("timed out") || lower.includes("timeout")) {
            return "Connection timed out";
        }
        const cleaned = raw.replace(/^Call failed:\s*/i, "").replace(/^GDBus\.Error:[^:]+:\s*/i, "").trim();
        return cleaned || "Connection failed";
    }

    // Only connect in response to an explicit user action.
    function connect() {
        if (root.connecting || root.connected) return Promise.resolve();
        root.lastError = "";
        root.connecting = true;
        root.stoppingConnection = false;
        root._connectPhase = "checking";
        root._cancelPromise = null;
        connectWatchdogTimer.restart();
        const shouldProceed = () => !root.stoppingConnection;

        const ensurePaired = root.paired
            ? Promise.resolve()
            : root.updateInfo().then(ok => {
                if (!shouldProceed()) throw new Error("Connection stopped");
                if (!ok) throw new Error("Could not check device pairing status");
                if (!root.paired) {
                    root._connectPhase = "pairing";
                    return BluetoothService.pairDevice(address, shouldProceed);
                }
                return Promise.resolve();
            });

        const p = ensurePaired
            .then(() => {
                if (!shouldProceed()) throw new Error("Connection stopped");
                root._connectPhase = "connecting";
                return BluetoothService.connectDevice(address, shouldProceed);
            })
            .then(res => {
                if (!shouldProceed()) return res;
                root.lastError = "";
                if (!root.trusted) {
                    BluetoothService.trustDevice(address);
                }
                root.scheduleDefaultAudioSinkSwitch();
                return res;
            });

        return Promise.resolve(p).catch(e => {
            if (!root.stoppingConnection && !root.connected) {
                root.lastError = root.formatConnectError(e);
            }
            if (!root.stoppingConnection) console.error(`Failed to connect to ${address}: ${e}`);
        }).finally(() => Promise.resolve(root._cancelPromise).then(() => {
            connectWatchdogTimer.stop();
            root.connecting = false;
            root.stoppingConnection = false;
            root._connectPhase = "";
            root._cancelPromise = null;
            root.updateInfo();
        }));
    }

    function stopConnecting() {
        if (!root.connecting || root.stoppingConnection) return;
        root.stoppingConnection = true;
        if (root._connectPhase === "pairing" || root._connectPhase === "connecting") {
            root._cancelPromise = BluetoothService.cancelDeviceOperation(address, root._connectPhase === "pairing");
        }
    }

    function updateInfo() {
        return BluetoothService.runAsync(["timeout", "5", "bluetoothctl", "info", address]).then(text => {
            return new Promise(resolve => Qt.callLater(() => {
                const lines = text.split("\n");
                let parsedUuids = [];
                for (const line of lines) {
                    const trimmed = line.trim();
                    if (trimmed.startsWith("Paired:")) {
                        root.paired = trimmed.includes("yes");
                    } else if (trimmed.startsWith("Connected:")) {
                        root.connected = trimmed.includes("yes");
                        if (root.connected) {
                            root.lastError = "";
                        }
                    } else if (trimmed.startsWith("Trusted:")) {
                        root.trusted = trimmed.includes("yes");
                    } else if (trimmed.startsWith("Blocked:")) {
                        root.blocked = trimmed.includes("yes");
                    } else if (trimmed.startsWith("Icon:")) {
                        root.icon = trimmed.split(":")[1]?.trim() || "bluetooth";
                    } else if (trimmed.startsWith("Name:")) {
                        const parsedName = trimmed.substring(5).trim();
                        if (parsedName) root.name = parsedName;
                    } else if (trimmed.startsWith("Alias:")) {
                        root.alias = trimmed.substring(6).trim();
                    } else if (trimmed.startsWith("Class:")) {
                        root.devClass = trimmed.substring(6).trim();
                    } else if (trimmed.startsWith("Modalias:")) {
                        root.modalias = trimmed.substring(9).trim();
                    } else if (trimmed.startsWith("RSSI:")) {
                        const match = trimmed.match(/(-?\d+)/);
                        if (match) root.rssi = `${match[1]} dBm`;
                    } else if (trimmed.startsWith("UUID:")) {
                        const uuidPart = trimmed.substring(5).trim();
                        parsedUuids.push(uuidPart);
                    } else if (trimmed.startsWith("Battery Percentage:")) {
                        const match = trimmed.match(/\((\d+)\)/);
                        if (match) {
                            const parsed = parseInt(match[1], 10);
                            root.battery = isNaN(parsed) ? -1 : parsed;
                        }
                    }
                }
                const nextUuidsString = parsedUuids.join("\n");
                if (root.uuidsString !== nextUuidsString) {
                    root.uuidsList = parsedUuids;
                    root.uuidsString = nextUuidsString;
                }
                root._hasInitialInfo = true;
                if (root.connected) {
                    if (!root.isSwitchingCodec) {
                        root.updateCodecs();
                    }
                } else {
                    root.rollbackCodec();
                    if (root.supportedCodecs.length > 0) {
                        root.supportedCodecs = [];
                    }
                    if (root.activeCodec !== "") {
                        root.activeCodec = "";
                    }
                }
                root.infoUpdated();
                resolve(true);
            }));
        }).catch(e => {
            console.error(`Failed to get info for ${address}: ${e}`);
            return false;
        });
    }

    function setDeviceProperty(propName: string, sig: string, value: string) {
        const objPath = BluetoothService.deviceObjectPath(root.address);
        return BluetoothService.runAsync(["busctl", "set-property", "org.bluez", objPath, "org.bluez.Device1", propName, sig, value]);
    }

    function disconnect() {
        root.lastError = "";
        return BluetoothService.disconnectDevice(address).catch(e => {
            root.lastError = root.formatConnectError(e);
        }).finally(() => root.updateInfo());
    }

    function pair() {
        root.lastError = "";
        BluetoothService.pairDevice(address).catch(e => {
            root.lastError = root.formatConnectError(e);
        });
    }

    function trust() {
        setDeviceProperty("Trusted", "b", "true").then(() => {
            root.trusted = true;
            root.updateInfo();
        }).catch(e => {
            console.error(`Failed to trust ${address}: ${e}`);
        });
    }

    function untrust() {
        setDeviceProperty("Trusted", "b", "false").then(() => {
            root.trusted = false;
            root.updateInfo();
        }).catch(e => {
            console.error(`Failed to untrust ${address}: ${e}`);
        });
    }

    function toggleTrust() {
        if (root.trusted) {
            untrust();
        } else {
            trust();
        }
    }

    function block() {
        setDeviceProperty("Blocked", "b", "true").then(() => {
            root.blocked = true;
            root.updateInfo();
        }).catch(e => {
            console.error(`Failed to block ${address}: ${e}`);
        });
    }

    function unblock() {
        setDeviceProperty("Blocked", "b", "false").then(() => {
            root.blocked = false;
            root.updateInfo();
        }).catch(e => {
            console.error(`Failed to unblock ${address}: ${e}`);
        });
    }

    function toggleBlock() {
        if (root.blocked) {
            unblock();
        } else {
            block();
        }
    }

    function setAlias(newAlias) {
        const clean = (newAlias || "").trim();
        return setDeviceProperty("Alias", "s", clean).then(() => {
            root.alias = clean;
            root.updateInfo();
        }).catch(e => {
            console.error(`Failed to set alias for ${address}: ${e}`);
        });
    }

    function sendFile() {
        Quickshell.execDetached(["blueman-sendto", "-d", address]);
    }

    function forget() {
        BluetoothService.removeDevice(address);
    }

    function codecListsEqual(a, b): bool {
        if (!a || !b || a.length !== b.length) return false;
        for (let i = 0; i < a.length; i++) {
            if (!a[i] || !b[i]) return false;
            if (a[i].key !== b[i].key || a[i].label !== b[i].label || a[i].active !== b[i].active) {
                return false;
            }
        }
        return true;
    }

    function updateCodecs() {
        if (!connected) {
            if (supportedCodecs.length > 0) supportedCodecs = [];
            if (activeCodec !== "") activeCodec = "";
            return;
        }
        const expectedCard = "bluez_card." + address.replace(/:/g, "_");
        BluetoothService.runAsync(["pactl", "--format=json", "list", "cards"]).then(output => {
            try {
                const cards = JSON.parse(output);
                let card = null;
                for (let i = 0; i < cards.length; i++) {
                    const c = cards[i];
                    if (c.name === expectedCard || c.properties?.["api.bluez5.address"] === address) {
                        card = c;
                        break;
                    }
                }
                if (!card) {
                    if (supportedCodecs.length > 0) supportedCodecs = [];
                    if (activeCodec !== "") activeCodec = "";
                    return;
                }
                // Only update activeCodec if not in the middle of an optimistic switch
                const nextActive = card.active_profile || "";
                if (!root.isSwitchingCodec && root.activeCodec !== nextActive) {
                    root.activeCodec = nextActive;
                }
                const list = [];
                const profiles = card.profiles || {};
                for (const key in profiles) {
                    if (key === "off") continue;
                    const p = profiles[key];
                    if (p.available === false) continue;
                    let label = "";
                    const desc = p.description || "";
                    const m = desc.match(/codec ([^)]+)/i);
                    if (m) {
                        let raw = m[1].trim();
                        if (raw.toLowerCase() === "msbc") raw = "mSBC";
                        else raw = raw.toUpperCase();
                        if (key.startsWith("headset-head-unit")) {
                            label = raw + " (Mic)";
                        } else {
                            label = raw;
                        }
                    } else if (key.startsWith("headset-head-unit")) {
                        if (desc.includes("MSBC") || desc.includes("mSBC")) label = "mSBC (Mic)";
                        else if (desc.includes("CVSD")) label = "CVSD (Mic)";
                        else label = "Handsfree (Mic)";
                    } else {
                        label = key;
                    }
                    list.push({
                        key: key,
                        label: label,
                        active: key === card.active_profile
                    });
                }
                // Priority ranking: LDAC > aptX-HD > aptX > SBC-XQ > AAC > SBC > mSBC > CVSD
                function getCodecRank(lbl, k) {
                    if (k.startsWith("a2dp")) {
                        if (lbl.includes("LDAC")) return 100;
                        if (lbl.includes("APTX-HD")) return 90;
                        if (lbl.includes("APTX")) return 80;
                        if (lbl.includes("SBC-XQ")) return 70;
                        if (lbl.includes("AAC")) return 60;
                        if (lbl.includes("SBC")) return 50;
                        return 40;
                    }
                    if (lbl.includes("MSBC") || lbl.includes("mSBC")) return 20;
                    if (lbl.includes("CVSD")) return 10;
                    return 0;
                }
                list.sort((a, b) => getCodecRank(b.label, b.key) - getCodecRank(a.label, a.key));
                // Avoid reassigning identical arrays so Repeater pills do not rebuild and flicker every poll
                if (!root.codecListsEqual(root.supportedCodecs, list)) {
                    root.supportedCodecs = list;
                }
            } catch (e) {
                console.error("Failed to parse audio codecs for " + address + ": " + e);
            }
        }).catch(e => {});
    }

    function setCodec(profileKey) {
        if (!connected || !profileKey) return;
        const currentTarget = root.pendingCodec || root.activeCodec;
        if (profileKey === currentTarget) return;

        // Remember previous state in case rollback is needed
        root.previousCodec = root.activeCodec;
        // Optimistic UI state immediately set
        root.pendingCodec = profileKey;

        // Arm safety timeout watchdog (3.5s)
        codecWatchdogTimer.restart();

        const expectedCard = "bluez_card." + address.replace(/:/g, "_");
        BluetoothService.runAsync(["pactl", "set-card-profile", expectedCard, profileKey]).then(() => {
            // Trigger verification after brief settling window
            codecVerifyTimer.restart();
        }).catch(e => {
            console.error(`Failed to switch codec for ${address} to ${profileKey}:`, e);
            root.rollbackCodec();
        });
    }

    function rollbackCodec() {
        const failedCodec = root.pendingCodec;
        codecWatchdogTimer.stop();
        codecVerifyTimer.stop();
        codecRetryTimer.stop();
        root.pendingCodec = "";
        root.updateCodecs();

        if (failedCodec) {
            console.warn(`[Bluetooth] Failed to switch codec to ${failedCodec} for ${root.displayName} (${root.address}), rolled back to ${root.previousCodec}`);
        }
    }

    function verifyAndFinalizeCodec() {
        if (!root.connected || !root.pendingCodec) {
            root.rollbackCodec();
            return;
        }

        const expectedCard = "bluez_card." + address.replace(/:/g, "_");
        BluetoothService.runAsync(["pactl", "--format=json", "list", "cards"]).then(output => {
            try {
                const cards = JSON.parse(output);
                let card = null;
                for (let i = 0; i < cards.length; i++) {
                    const c = cards[i];
                    if (c.name === expectedCard || c.properties?.["api.bluez5.address"] === address) {
                        card = c;
                        break;
                    }
                }
                if (!card) {
                    root.rollbackCodec();
                    return;
                }

                if (card.active_profile === root.pendingCodec) {
                    // Success! Confirmed by PipeWire
                    codecWatchdogTimer.stop();
                    codecRetryTimer.stop();
                    const switchedCodec = root.pendingCodec;
                    root.activeCodec = card.active_profile;
                    root.pendingCodec = "";
                    root.updateCodecs();
                    root.scheduleDefaultAudioSinkSwitch();
                    console.log(`[Bluetooth] Successfully switched audio codec to ${switchedCodec} for ${root.displayName} (${root.address})`);
                } else if (codecWatchdogTimer.running) {
                    // Stream still renegotiating, retry verification in 250ms
                    codecRetryTimer.restart();
                } else {
                    // Watchdog timed out
                    root.rollbackCodec();
                }
            } catch (e) {
                if (codecWatchdogTimer.running) {
                    codecRetryTimer.restart();
                } else {
                    root.rollbackCodec();
                }
            }
        }).catch(e => {
            if (codecWatchdogTimer.running) {
                codecRetryTimer.restart();
            } else {
                root.rollbackCodec();
            }
        });
    }
}
