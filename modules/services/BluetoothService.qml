pragma Singleton
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.globals

Singleton {
    id: root

    property bool enabled: false
    property bool discovering: false
    property bool connected: false
    property int connectedDevices: 0
    property bool discoverable: false
    property string adapterName: ""
    property string adapterAddress: ""
    property string adapterInterface: "hci0"
    
    readonly property list<BluetoothDevice> devices: []
    
    // Cached sorted device list - only updates when devices change
    property var friendlyDeviceList: []
    property var _friendlySignature: []
    
    // Queue for batching updateInfo calls
    property var pendingInfoUpdates: []
    property bool isProcessingInfoQueue: false
    property bool isUpdating: false
    property bool _isStatusPolling: false
    property bool wasEnabledBeforeSleep: false
    property var pairedRecency: []

    property var pairedStateConnections: Connections {
        target: StateService
        function onStateLoaded() {
            const saved = StateService.get("bluetoothPairingOrder", []);
            if (Array.isArray(saved)) {
                root.pairedRecency = root.pairedRecency.concat(saved.filter(a => !root.pairedRecency.includes(a)));
                if (root.pairedRecency.length) StateService.set("bluetoothPairingOrder", root.pairedRecency);
            }
        }
    }

    function rememberPairing(address: string) {
        const addr = (address || "").trim().toUpperCase();
        if (!addr) return;
        root.pairedRecency = [addr].concat(root.pairedRecency.filter(a => a !== addr));
        if (StateService.initialized) StateService.set("bluetoothPairingOrder", root.pairedRecency);
    }

    property var suspendConnections: Connections {
        target: SuspendManager
        function onPreparingForSleep() {
            root.wasEnabledBeforeSleep = root.enabled;
            if (discovering) {
                root.stopDiscovery();
            }
            scanTimer.stop();
            infoQueueTimer.stop();
        }
        function onWakingUp() {
            // Re-sync status after wake
            wakeSyncTimer.restart();

            // Restore state if it was enabled
            if (root.wasEnabledBeforeSleep) {
                root.setEnabled(true);
            }
        }
    }

    property var wakeSyncTimer: Timer {
        id: wakeSyncTimer
        interval: 3000
        repeat: false
        onTriggered: {
            root.updateStatus();
            if (root.enabled) {
                root.updateDevices();
            }
        }
    }

    function isMacLikeName(dev): bool {
        if (!dev) return true;
        const dn = (dev.displayName || "").trim();
        if (!dn || dn === "Unknown") return true;
        const addrUpper = (dev.address || "").trim().toUpperCase();
        const dashed = addrUpper.replace(/:/g, "-");
        const upper = dn.toUpperCase();
        return upper === addrUpper || upper === dashed;
    }

    function updateFriendlyList() {
        const sorted = [...devices].sort((a, b) => {
            // Connected devices first
            if (a.connected && !b.connected) return -1;
            if (!a.connected && b.connected) return 1;
            // Then paired devices
            if (a.paired && !b.paired) return -1;
            if (!a.paired && b.paired) return 1;
            // Prefer devices with a real advertised name over raw MAC-only BLE beacons
            const aMac = isMacLikeName(a);
            const bMac = isMacLikeName(b);
            if (!aMac && bMac) return -1;
            if (aMac && !bMac) return 1;
            // Then by name
            return (a.displayName || a.name || "").localeCompare(b.displayName || b.name || "");
        });

        const nextSig = sorted.map(d => d
            ? `${d.address}|${d.connected ? 1 : 0}|${d.paired ? 1 : 0}|${d.displayName || ""}`
            : "");

        // Compare against value snapshot (not mutable object references) so real state/name updates propagate
        if (_friendlySignature.length === nextSig.length) {
            let same = true;
            for (let i = 0; i < nextSig.length; i++) {
                if (_friendlySignature[i] !== nextSig[i]) {
                    same = false;
                    break;
                }
            }
            if (same) return;
        }

        _friendlySignature = nextSig;
        friendlyDeviceList = sorted;
    }

    function ingestDiscoveredDevice(address: string, name: string) {
        if (!address) return;
        const cleanAddr = address.trim().toUpperCase();
        const cleanName = (name || "").trim() || "Unknown";

        const rDevices = root.devices;
        const existing = rDevices.find(d => d && d.address.toUpperCase() === cleanAddr);
        if (existing) {
            if (cleanName !== "Unknown" && existing.name !== cleanName) {
                existing.name = cleanName;
                root.updateFriendlyList();
            }
            return;
        }

        const newDevice = deviceComp.createObject(root, {
            address: cleanAddr,
            name: cleanName
        });
        rDevices.push(newDevice);
        root.queueInfoUpdate(newDevice);
        root.updateFriendlyList();
    }

    // Batch process info updates with delay between each
    function queueInfoUpdate(device: BluetoothDevice) {
        if (pendingInfoUpdates.indexOf(device) === -1) {
            pendingInfoUpdates.push(device);
        }
        if (!isProcessingInfoQueue) {
            processNextInfoUpdate();
        }
    }

    function processNextInfoUpdate() {
        if (pendingInfoUpdates.length === 0) {
            isProcessingInfoQueue = false;
            updateFriendlyList();
            return;
        }
        
        isProcessingInfoQueue = true;
        const device = pendingInfoUpdates.shift();
        if (device) {
            device.updateInfo();
        }
        // Process next after a small delay
        infoQueueTimer.restart();
    }

    Timer {
        id: infoQueueTimer
        interval: 50  // 50ms between each info request
        running: false
        repeat: false
        onTriggered: {
            if (!SuspendManager.isSuspending) {
                root.processNextInfoUpdate();
            }
        }
    }

    Component {
        id: asyncProcessComp
        Process {
            id: internalProc
            property var resolve
            property var reject
            property string buffer: ""
            property string errorBuffer: ""
            
            stdout: SplitParser {
                onRead: data => internalProc.buffer += data + "\n"
            }
            
            stderr: SplitParser {
                onRead: data => internalProc.errorBuffer += data + "\n"
            }
            
            onExited: (exitCode, exitStatus) => {
                if (exitCode === 0) resolve(buffer.trim());
                else reject(errorBuffer.trim() || `Process exited with code ${exitCode}`);
                destroy();
            }
        }
    }

    Component {
        id: delayTimerComp
        Timer {
            property var resolve
            repeat: false
            onTriggered: {
                if (resolve) resolve();
                destroy();
            }
        }
    }

    function delay(ms: int) {
        return new Promise(resolve => {
            const t = delayTimerComp.createObject(root, {
                interval: ms,
                resolve: resolve
            });
            t.running = true;
        });
    }

    function adapterObjectPath(): string {
        return "/org/bluez/" + (root.adapterInterface || "hci0");
    }

    function deviceObjectPath(address: string): string {
        const cleanAddr = (address || "").trim().toUpperCase().replace(/:/g, "_");
        return adapterObjectPath() + "/dev_" + cleanAddr;
    }

    function runAsync(command, environment = {}) {
        return new Promise((resolve, reject) => {
            const proc = asyncProcessComp.createObject(root, {
                command: command,
                environment: environment,
                resolve: resolve,
                reject: reject
            });
            proc.running = true;
        });
    }

    // Control functions
    function setEnabled(value: bool): void {
        if (SuspendManager.isSuspending) return;
        isUpdating = true;
        runAsync(["busctl", "set-property", "org.bluez", adapterObjectPath(), "org.bluez.Adapter1", "Powered", "b", value ? "true" : "false"]).then(() => {
            updateStatus();
            if (value) updateDevices();
            isUpdating = false;
        }).catch(e => {
            isUpdating = false;
        });
    }

    function toggle(): void {
        setEnabled(!enabled);
    }

    function startDiscovery(): void {
        if (!enabled || SuspendManager.isSuspending) return;
        if (scanProcess.running) {
            scanTimer.restart();
            updateDevices();
            return;
        }
        discovering = true;
        scanTimer.restart();
        scanProcess.running = true;
        updateDevices();
    }

    function stopDiscovery(): void {
        discovering = false;
        scanTimer.stop();
        if (scanProcess.running) {
            scanProcess.running = false;
        }
        if (enabled) {
            updateDevices();
        }
    }

    function ensureDiscoveryStopped() {
        if (scanProcess.running || discovering) {
            stopDiscovery();
            // Give BlueZ/adapter a brief window to halt inquiry/LE scan before paging/pairing
            return delay(250);
        }
        return Promise.resolve();
    }

    function setDiscoverable(value: bool): void {
        runAsync(["busctl", "set-property", "org.bluez", adapterObjectPath(), "org.bluez.Adapter1", "Discoverable", "b", value ? "true" : "false"]).then(() => {
            discoverable = value;
        }).catch(e => {});
    }

    function connectDevice(address: string, shouldProceed) {
        isUpdating = true;
        return ensureDiscoveryStopped().then(() => {
            if (shouldProceed && !shouldProceed()) throw new Error("Connection stopped");
            return runAsync(["busctl", "--timeout=20", "call", "org.bluez", deviceObjectPath(address), "org.bluez.Device1", "Connect"]);
        }).catch(e => {
            const msg = String(e || "");
            if (msg.includes("AlreadyConnected") || msg.includes("Already Connected")) {
                return "";
            }
            throw e;
        }).then(res => {
            updateStatus();
            updateDevices();
            isUpdating = false;
            return res;
        }).catch(e => {
            updateStatus();
            updateDevices();
            isUpdating = false;
            throw e;
        });
    }

    function disconnectDevice(address: string) {
        isUpdating = true;
        return runAsync(["busctl", "--timeout=10", "call", "org.bluez", deviceObjectPath(address), "org.bluez.Device1", "Disconnect"]).then(res => {
            updateStatus();
            updateDevices();
            isUpdating = false;
            return res;
        }).catch(e => {
            updateStatus();
            updateDevices();
            isUpdating = false;
            throw e;
        });
    }

    function pairDevice(address: string, shouldProceed) {
        isUpdating = true;
        const cleanAddr = (address || "").trim().toUpperCase();
        const scriptPath = Quickshell.shellDir + "/scripts/bt_pair.py";
        return ensureDiscoveryStopped().then(() => {
            if (shouldProceed && !shouldProceed()) throw new Error("Connection stopped");
            return runAsync(["python3", scriptPath, cleanAddr, root.adapterInterface || "hci0"]);
        }).then(res => {
            root.rememberPairing(cleanAddr);
            updateDevices();
            isUpdating = false;
            return res;
        }).catch(e => {
            updateDevices();
            isUpdating = false;
            throw e;
        });
    }

    function cancelDeviceOperation(address: string, pairing: bool) {
        const method = pairing ? "CancelPairing" : "Disconnect";
        return runAsync(["busctl", "--timeout=10", "call", "org.bluez", deviceObjectPath(address), "org.bluez.Device1", method]).catch(() => {});
    }

    function trustDevice(address: string): void {
        runAsync(["busctl", "set-property", "org.bluez", deviceObjectPath(address), "org.bluez.Device1", "Trusted", "b", "true"]).catch(e => {});
    }

    function removeDevice(address: string) {
        if (!address) return;
        const cleanAddr = address.trim().toUpperCase();
        isUpdating = true;

        // Immediately prune from in-memory list
        const rDevs = root.devices;
        for (let i = rDevs.length - 1; i >= 0; i--) {
            const dev = rDevs[i];
            if (dev && dev.address.toUpperCase() === cleanAddr) {
                rDevs.splice(i, 1);
                dev.destroy();
                break;
            }
        }
        root.updateFriendlyList();

        return runAsync(["busctl", "--timeout=10", "call", "org.bluez", adapterObjectPath(), "org.bluez.Adapter1", "RemoveDevice", "o", deviceObjectPath(cleanAddr)]).then((res) => {
            updateStatus();
            updateDevices();
            isUpdating = false;
            return res;
        }).catch(e => {
            updateStatus();
            updateDevices();
            isUpdating = false;
        });
    }

    Timer {
        id: updateDebouncer
        interval: 200
        repeat: false
        onTriggered: root.performUpdate()
    }

    function updateStatus() {
        updateDebouncer.restart();
    }

    function performUpdate() {
        if (_isStatusPolling) return;
        _isStatusPolling = true;
        checkPowerProcess.running = true;
    }

    // Timers
    Timer {
        id: updateTimer
        interval: 2000
        // Poll whenever Bluetooth is enabled and ANY menu/window is visible
        running: root.enabled && !SuspendManager.isSuspending && (GlobalStates.bluetoothWindowVisible || GlobalStates.dashboardOpen || GlobalStates.settingsWindowVisible || GlobalStates.launcherOpen || GlobalStates.overviewOpen)
        repeat: true
        onTriggered: {
            root.updateStatus();
            root.updateDevices();
        }
    }

    Timer {
        id: scanTimer
        interval: 15000
        running: false
        repeat: false
        onTriggered: root.stopDiscovery()
    }

    Timer {
        id: scanUpdateDebouncer
        interval: 400
        repeat: false
        onTriggered: {
            if (root.enabled) {
                root.updateDevices();
            }
        }
    }

    Process {
        id: scanProcess
        command: ["bluetoothctl", "--timeout", "30", "scan", "on"]
        running: false
        environment: ({
            LANG: "C.UTF-8",
            LC_ALL: "C.UTF-8"
        })
        stdout: SplitParser {
            onRead: (data) => {
                const clean = data.replace(/\x1B\[[0-9;]*[a-zA-Z]/g, "").trim();
                if (!clean) return;
                if (clean.startsWith("[DEL]")) {
                    scanUpdateDebouncer.restart();
                    return;
                }

                if (clean.includes("RSSI:")) {
                    const rMatch = clean.match(/Device\s+([0-9A-Fa-f:]{17})\s+RSSI:\s*(-?\d+)/);
                    if (rMatch) {
                        const addr = rMatch[1].toUpperCase();
                        const dev = root.devices.find(d => d && d.address.toUpperCase() === addr);
                        if (dev) {
                            dev.rssi = `${rMatch[2]} dBm`;
                        } else {
                            scanUpdateDebouncer.restart();
                        }
                    }
                    return;
                }

                if (clean.startsWith("[NEW]")) {
                    const matchNew = clean.match(/Device\s+([0-9A-Fa-f:]{17})(?:\s+(.*))?/);
                    if (matchNew) {
                        root.ingestDiscoveredDevice(matchNew[1], matchNew[2] || "");
                    }
                    scanUpdateDebouncer.restart();
                } else if (clean.startsWith("[CHG]")) {
                    const matchName = clean.match(/Device\s+([0-9A-Fa-f:]{17})\s+(?:Name|Alias):\s*(.+)/);
                    if (matchName) {
                        root.ingestDiscoveredDevice(matchName[1], matchName[2]);
                        scanUpdateDebouncer.restart();
                    } else {
                        const matchAny = clean.match(/Device\s+([0-9A-Fa-f:]{17})\b/);
                        if (matchAny) {
                            const addr = matchAny[1].toUpperCase();
                            if (!root.devices.find(d => d && d.address.toUpperCase() === addr)) {
                                scanUpdateDebouncer.restart();
                            }
                        }
                    }
                }
            }
        }
        onRunningChanged: {
            root.discovering = running;
            if (!running) {
                scanTimer.stop();
                root.updateDevices();
            }
        }
        onExited: (exitCode, exitStatus) => {
            root.discovering = false;
            root.updateDevices();
        }
    }

    // Processes
    Process {
        id: checkPowerProcess
        command: ["bluetoothctl", "show"]
        running: true
        property string buffer: ""
        stdout: SplitParser {
            onRead: (data) => {
                checkPowerProcess.buffer += data + "\n";
            }
        }
        onExited: (exitCode, exitStatus) => {
            const text = checkPowerProcess.buffer;
            checkPowerProcess.buffer = "";
            if (exitCode !== 0) {
                root._isStatusPolling = false;
                return;
            }
            const lines = text.split("\n");
            let isPowered = false;
            for (let i = 0; i < lines.length; i++) {
                const line = lines[i].trim();
                if (line.startsWith("Controller ")) {
                    root.adapterAddress = line.split(" ")[1] || "";
                } else if (line.startsWith("Name:")) {
                    root.adapterName = line.split(":", 2)[1]?.trim() || "";
                } else if (line.startsWith("Powered:")) {
                    isPowered = line.includes("yes");
                } else if (line.startsWith("Discoverable:")) {
                    root.discoverable = line.includes("yes");
                }
            }
            const wasEnabled = root.enabled;
            root.enabled = isPowered;
            root.discovering = scanProcess.running;

            if (root.enabled) {
                if (!wasEnabled) {
                    root.updateDevices();
                }
                if (!checkConnectedProcess.running) {
                    checkConnectedProcess.running = true;
                } else {
                    root._isStatusPolling = false;
                }
            } else {
                if (scanProcess.running) scanProcess.running = false;
                root.connected = false;
                root.connectedDevices = 0;
                root.discovering = false;
                root._isStatusPolling = false;
            }
        }
    }

    Process {
        id: checkConnectedProcess
        command: ["bluetoothctl", "devices", "Connected"]
        running: false
        property string buffer: ""
        stdout: SplitParser {
            onRead: (data) => {
                checkConnectedProcess.buffer += data + "\n";
            }
        }
        onExited: (exitCode, exitStatus) => {
            const text = checkConnectedProcess.buffer;
            checkConnectedProcess.buffer = "";
            if (exitCode !== 0) {
                root._isStatusPolling = false;
                return;
            }
            const lines = text
                .replace(/\x1B\[[0-9;]*[a-zA-Z]/g, "")
                .split("\n")
                .map(l => l.trim())
                .filter(l => l.startsWith("Device "));
            const connectedAddrs = [];
            for (let i = 0; i < lines.length; i++) {
                const parts = lines[i].split(" ");
                if (parts.length >= 2 && parts[1]) {
                    connectedAddrs.push(parts[1].trim().toUpperCase());
                }
            }

            root.connectedDevices = connectedAddrs.length;
            root.connected = connectedAddrs.length > 0;
            root._isStatusPolling = false;

            // Immediately synchronize each device's connected property
            const rDevs = root.devices;
            let listChanged = false;
            for (let i = 0; i < rDevs.length; i++) {
                const dev = rDevs[i];
                const shouldBeConnected = connectedAddrs.indexOf(dev.address.toUpperCase()) !== -1;
                if (dev.connected !== shouldBeConnected) {
                    dev.connected = shouldBeConnected;
                    dev.updateInfo();
                    listChanged = true;
                }
            }
            if (listChanged) {
                root.updateFriendlyList();
            }
        }
    }

    property bool _pendingDeviceUpdate: false

    function updateDevices() {
        if (getDevicesProcess.running) {
            _pendingDeviceUpdate = true;
            return;
        }
        getDevicesProcess.running = true;
    }

    Process {
        id: getDevicesProcess
        command: ["bluetoothctl", "devices"]
        running: false
        property string buffer: ""
        environment: ({
            LANG: "C.UTF-8",
            LC_ALL: "C.UTF-8"
        })
        stdout: SplitParser {
            onRead: data => {
                getDevicesProcess.buffer += data + "\n";
            }
        }
        onExited: (exitCode, exitStatus) => {
            const text = getDevicesProcess.buffer;
            getDevicesProcess.buffer = "";

            if (_pendingDeviceUpdate) {
                _pendingDeviceUpdate = false;
                Qt.callLater(() => {
                    getDevicesProcess.running = true;
                });
            }

            if (exitCode !== 0 && text.trim() === "") return;

            Qt.callLater(() => {
                const deviceLines = text
                    .replace(/\x1B\[[0-9;]*[a-zA-Z]/g, "")
                    .split("\n")
                    .map(l => l.trim())
                    .filter(l => l.startsWith("Device "));
                const deviceDataList = [];
                for (let i = 0; i < deviceLines.length; i++) {
                    const line = deviceLines[i];
                    const parts = line.split(" ");
                    if (parts.length < 2) continue;
                    deviceDataList.push({
                        address: parts[1].trim().toUpperCase(),
                        name: parts.slice(2).join(" ").trim() || "Unknown"
                    });
                }

                const rDevices = root.devices;

                // Prune devices BlueZ no longer reports (unless currently connected or connecting)
                if (exitCode === 0) {
                    for (let i = rDevices.length - 1; i >= 0; i--) {
                        const rd = rDevices[i];
                        if (!rd) {
                            rDevices.splice(i, 1);
                            continue;
                        }
                        if (rd.connected || rd.connecting) continue;
                        const addr = rd.address.toUpperCase();
                        if (!deviceDataList.find(d => d.address === addr)) {
                            rDevices.splice(i, 1);
                            rd.destroy();
                        }
                    }
                }

                // Add or update devices
                for (let i = 0; i < deviceDataList.length; i++) {
                    const data = deviceDataList[i];
                    const existing = rDevices.find(d => d && d.address.toUpperCase() === data.address);
                    if (existing) {
                        if (data.name !== "Unknown" && existing.name !== data.name) {
                            existing.name = data.name;
                        }
                        root.queueInfoUpdate(existing);
                    } else {
                        const newDevice = deviceComp.createObject(root, {
                            address: data.address,
                            name: data.name
                        });
                        rDevices.push(newDevice);
                        root.queueInfoUpdate(newDevice);
                    }
                }

                root.updateFriendlyList();
            });
        }
    }

    Component {
        id: deviceComp
        BluetoothDevice {}
    }

    property bool _initialized: false

    function initialize() {
        if (_initialized) {
            updateStatus();
            if (enabled) updateDevices();
            return;
        }
        _initialized = true;
        updateStatus();
        updateDevices();
    }

    Component.onCompleted: {
        if (StateService.initialized) {
            const saved = StateService.get("bluetoothPairingOrder", []);
            if (Array.isArray(saved)) root.pairedRecency = saved;
        }
        initialize();
    }
}
