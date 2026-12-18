pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.modules.components
import qs.modules.globals
import qs.modules.services
import qs.modules.theme
import qs.config

FloatingWindow {
    id: bluetoothWindow

    implicitWidth: 670
    implicitHeight: 560
    title: "Bluetooth Manager"
    visible: GlobalStates.bluetoothWindowVisible

    color: "transparent"

    property string searchText: ""
    property string activeFilter: "all" // "all", "connected", "paired"
    property string openedDeviceAddress: ""
    property var selectedInfoDevice: null
    property var renamingDevice: null
    property string renameInputText: ""
    property bool hideUnnamed: false
    property string sortBy: "default" // "default", "rssi", "name"
    property bool _ready: false

    function screenByName(name) {
        if (!name) return null;
        for (let i = 0; i < Quickshell.screens.length; i++) {
            if (Quickshell.screens[i].name === name) {
                return Quickshell.screens[i];
            }
        }
        return null;
    }

    function preparePlacement() {
        const targetScreen = screenByName(GlobalStates.bluetoothTargetScreenName || AxctlService.focusedMonitor?.name || "");
        if (targetScreen) {
            bluetoothWindow.screen = targetScreen;
        }
        placementTimer.attempts = 0;
        placementTimer.restart();
    }

    function placeOnTargetWorkspace() {
        const targetWorkspace = GlobalStates.bluetoothTargetWorkspaceId || AxctlService.focusedMonitor?.activeWorkspace?.id || AxctlService.focusedWorkspace?.id || 0;
        if (!targetWorkspace) return false;

        const clients = AxctlService.clients.values || [];
        for (let i = 0; i < clients.length; i++) {
            const client = clients[i];
            if (client.title === bluetoothWindow.title) {
                if (client.workspace?.id !== targetWorkspace) {
                    AxctlService.dispatch(`movetoworkspacesilent ${targetWorkspace}, address:${client.address}`);
                }
                AxctlService.dispatch(`focuswindow address:${client.address}`);
                return true;
            }
        }
        return false;
    }

    Timer {
        id: placementTimer
        interval: 100
        repeat: true
        property int attempts: 0
        onTriggered: {
            attempts++;
            if (!bluetoothWindow.visible || bluetoothWindow.placeOnTargetWorkspace() || attempts >= 20) {
                stop();
            }
        }
    }

    Component.onCompleted: {
        preparePlacement();
        BluetoothService.initialize();
        if (BluetoothService.enabled) {
            BluetoothService.updateDevices();
        }
        Qt.callLater(() => { _ready = true; });
    }

    onVisibleChanged: {
        if (visible) {
            preparePlacement();
            const devs = BluetoothService.devices || [];
            // Reconcile and clear any stale connecting states
            for (let i = 0; i < devs.length; i++) {
                const d = devs[i];
                if (d && d.connecting && !d.connected) {
                    d.updateInfo();
                }
            }
            if (openedDeviceAddress === "") {
                const conn = devs.find(d => d && d.connected);
                if (conn) openedDeviceAddress = conn.address;
            }
            selectedInfoDevice = null;
            renamingDevice = null;
            BluetoothService.updateStatus();
            BluetoothService.updateDevices();
        }
        if (_ready && !visible) {
            GlobalStates.bluetoothWindowVisible = false;
        }
    }

    Connections {
        target: BluetoothService
        function onConnectedDevicesChanged() {
            if (bluetoothWindow.openedDeviceAddress === "") {
                const conn = (BluetoothService.devices || []).find(d => d && d.connected);
                if (conn) {
                    bluetoothWindow.openedDeviceAddress = conn.address;
                    conn.updateCodecs();
                }
            }
        }
        function onFriendlyDeviceListChanged() {
            const devs = BluetoothService.devices || [];
            if (bluetoothWindow.selectedInfoDevice && !devs.find(d => d.address === bluetoothWindow.selectedInfoDevice.address)) {
                bluetoothWindow.selectedInfoDevice = null;
            }
            if (bluetoothWindow.renamingDevice && !devs.find(d => d.address === bluetoothWindow.renamingDevice.address)) {
                bluetoothWindow.renamingDevice = null;
            }
            if (bluetoothWindow.openedDeviceAddress && !devs.find(d => d.address === bluetoothWindow.openedDeviceAddress)) {
                bluetoothWindow.openedDeviceAddress = "";
            }
        }
    }

    Timer {
        id: liveStatusPollTimer
        interval: 2000
        running: bluetoothWindow.visible && BluetoothService.enabled
        repeat: true
        onTriggered: {
            BluetoothService.updateStatus();
        }
    }

    Shortcut {
        sequence: "Escape"
        onActivated: {
            if (selectedInfoDevice) {
                selectedInfoDevice = null;
            } else if (renamingDevice) {
                renamingDevice = null;
            } else {
                GlobalStates.bluetoothWindowVisible = false;
            }
        }
    }

    // Window Body
    StyledRect {
        id: windowBg
        anchors.fill: parent
        variant: "bg"
        radius: 0
        clip: true

        ColumnLayout {
            anchors.fill: parent
            spacing: 0

            // ==================== 1. HEADER ROW ====================
            StyledRect {
                Layout.fillWidth: true
                Layout.preferredHeight: 54
                variant: "internalbg"
                radius: 0

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 6

                    // Bluetooth icon badge
                    StyledRect {
                        Layout.preferredWidth: 38
                        Layout.preferredHeight: 38
                        Layout.alignment: Qt.AlignVCenter
                        variant: BluetoothService.enabled ? "primary" : "surface"
                        radius: Styling.radius(0)

                        Text {
                            anchors.centerIn: parent
                            text: BluetoothService.enabled ? (BluetoothService.connected ? Icons.bluetoothConnected : Icons.bluetooth) : Icons.bluetoothOff
                            font.family: Icons.font
                            font.pixelSize: 18
                            color: BluetoothService.enabled ? Styling.srItem("primary") : Colors.overSurfaceVariant
                        }
                    }

                    // Title & Subtitle (Left aligned immediately next to badge)
                    Item {
                        Layout.preferredWidth: Math.max(headerTitleText.implicitWidth, headerSubtitleText.implicitWidth)
                        Layout.preferredHeight: 38
                        Layout.alignment: Qt.AlignVCenter

                        Column {
                            anchors.left: parent.left
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 2

                            Text {
                                id: headerTitleText
                                text: "Bluetooth"
                                font.family: Config.theme.font
                                font.pixelSize: 15
                                font.weight: Font.DemiBold
                                color: Colors.overBackground
                            }

                            Text {
                                id: headerSubtitleText
                                text: {
                                    if (!BluetoothService.enabled) return "Turned off";
                                    const conn = BluetoothService.connectedDevices;
                                    const total = BluetoothService.devices.length;
                                    return `${conn} connected • ${total} known devices`;
                                }
                                font.family: Config.theme.font
                                font.pixelSize: 12
                                color: Colors.overSurfaceVariant
                            }
                        }
                    }

                    // Flexible Spacer: Absorbs all horizontal space between title and controls
                    Item {
                        Layout.fillWidth: true
                    }

                    // Master Bluetooth Power Pill Toggle (No "Power" label)
                    Item {
                        Layout.preferredWidth: 44
                        Layout.preferredHeight: 24
                        Layout.alignment: Qt.AlignVCenter

                        Switch {
                            id: powerSwitch
                            anchors.fill: parent
                            padding: 0
                            checked: BluetoothService.enabled
                            onCheckedChanged: {
                                if (checked !== BluetoothService.enabled) {
                                    BluetoothService.setEnabled(checked);
                                }
                            }

                            indicator: Rectangle {
                                implicitWidth: 44
                                implicitHeight: 24
                                width: 44
                                height: 24
                                radius: height / 2
                                color: powerSwitch.checked ? Styling.srItem("overprimary") : Colors.surfaceBright
                                border.color: powerSwitch.checked ? Styling.srItem("overprimary") : Colors.outlineVariant
                                border.width: 1

                                Rectangle {
                                    x: powerSwitch.checked ? parent.width - width - 3 : 3
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.height - 6
                                    height: width
                                    radius: width / 2
                                    color: powerSwitch.checked ? Colors.overPrimary : Colors.overSurfaceVariant

                                    Behavior on x {
                                        enabled: Config.animDuration > 0
                                        NumberAnimation { duration: 140; easing.type: Easing.OutCubic }
                                    }
                                }
                            }

                            background: null

                            StyledToolTip {
                                visible: powerSwitch.hovered
                                tooltipText: powerSwitch.checked ? "Bluetooth: ON" : "Bluetooth: OFF"
                            }
                        }
                    }
                }
            }

            // ==================== 2. ADAPTER STRIP ====================
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 40
                color: Qt.rgba(Colors.surface.r, Colors.surface.g, Colors.surface.b, 0.6)
                border.color: Qt.rgba(255, 255, 255, 0.04)
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 18
                    spacing: 8

                    // Adapter icon and details
                    Text {
                        text: "📡"
                        font.pixelSize: 13
                        Layout.alignment: Qt.AlignVCenter
                    }

                    Text {
                        text: "Adapter: "
                        font.family: Config.theme.font
                        font.pixelSize: 12
                        color: Colors.overSurfaceVariant
                        Layout.alignment: Qt.AlignVCenter
                    }

                    Text {
                        text: BluetoothService.adapterName || "arch"
                        font.family: Config.theme.font
                        font.pixelSize: 12
                        font.weight: Font.Medium
                        color: Colors.overBackground
                        Layout.alignment: Qt.AlignVCenter
                    }

                    StyledRect {
                        Layout.preferredHeight: 20
                        Layout.alignment: Qt.AlignVCenter
                        variant: "common"
                        radius: 4

                        Text {
                            anchors.centerIn: parent
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            text: `${BluetoothService.adapterAddress || "00:00:00:00:00:00"} (${BluetoothService.adapterInterface || "hci0"})`
                            font.family: Config.theme.monoFont || "monospace"
                            font.pixelSize: 11
                            color: Colors.overSurfaceVariant
                            opacity: 0.8
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // "Discoverable to nearby" Ambxst Power Profile Button
                    StyledRect {
                        id: discBtnRect
                        Layout.preferredHeight: 32
                        Layout.preferredWidth: discContent.implicitWidth + 28
                        Layout.alignment: Qt.AlignVCenter
                        radius: Styling.radius(0)

                        readonly property bool isSelected: BluetoothService.discoverable
                        variant: isSelected ? "primary" : (discMouse.containsMouse ? "focus" : "common")

                        scale: discMouse.pressed ? 0.96 : 1.0
                        Behavior on scale {
                            enabled: Config.animDuration > 0
                            NumberAnimation { duration: 100; easing.type: Easing.OutQuart }
                        }

                        RowLayout {
                            id: discContent
                            anchors.centerIn: parent
                            spacing: 6

                            Text {
                                text: discBtnRect.isSelected ? "Discoverable to nearby" : "Not discoverable"
                                font.family: Config.theme.font
                                font.pixelSize: 12
                                font.weight: discBtnRect.isSelected ? Font.DemiBold : Font.Normal
                                color: discBtnRect.isSelected ? Styling.srItem("primary") : (discMouse.containsMouse ? Colors.overBackground : Colors.overSurfaceVariant)
                            }
                        }

                        MouseArea {
                            id: discMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            enabled: BluetoothService.enabled
                            onClicked: BluetoothService.setDiscoverable(!BluetoothService.discoverable)
                        }

                        StyledToolTip {
                            visible: discMouse.containsMouse
                            tooltipText: BluetoothService.discoverable ? "Device is discoverable to nearby bluetooth devices" : "Device is currently hidden from nearby devices"
                        }
                    }
                }
            }

            // ==================== 3. TOOLBAR ROW ====================
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: 48
                Layout.leftMargin: 18
                Layout.rightMargin: 18
                spacing: 8
                visible: BluetoothService.enabled

                // Search field
                StyledRect {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 36
                    Layout.alignment: Qt.AlignVCenter
                    variant: searchInput.activeFocus ? "focus" : "common"
                    radius: Styling.radius(0)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 12
                        spacing: 8

                        Text {
                            text: "🔍"
                            font.pixelSize: 13
                            opacity: 0.6
                            Layout.alignment: Qt.AlignVCenter
                        }

                        TextInput {
                            id: searchInput
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            text: bluetoothWindow.searchText
                            onTextChanged: bluetoothWindow.searchText = text
                            font.family: Config.theme.font
                            font.pixelSize: 13
                            color: Colors.overBackground
                            clip: true

                            Text {
                                text: "Search devices by name, MAC, or service..."
                                visible: !searchInput.text && !searchInput.activeFocus
                                font.family: Config.theme.font
                                font.pixelSize: 13
                                color: Colors.overSurfaceVariant
                                opacity: 0.6
                                anchors.verticalCenter: parent.verticalCenter
                            }
                        }

                        Text {
                            visible: searchInput.text !== ""
                            text: "✕"
                            font.pixelSize: 12
                            color: Colors.overSurfaceVariant
                            Layout.alignment: Qt.AlignVCenter
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    searchInput.text = "";
                                    bluetoothWindow.searchText = "";
                                }
                            }
                        }
                    }
                }

                // Filter Buttons Group with Ambxst Power Profile Dynamic Corner Morphing
                RowLayout {
                    id: filterButtonsRow
                    Layout.preferredHeight: 36
                    spacing: 4

                    readonly property real defaultRadius: Styling.radius(0)
                    readonly property real selectedRadius: Styling.radius(0) / 2

                    // [ All ] Button
                    StyledRect {
                        id: btnFilterAll
                        Layout.preferredWidth: 54
                        Layout.preferredHeight: 36
                        readonly property bool isSelected: bluetoothWindow.activeFilter === "all"
                        variant: isSelected ? "primary" : (mouseFilterAll.containsMouse ? "focus" : "common")

                        topLeftRadius: filterButtonsRow.defaultRadius
                        bottomLeftRadius: filterButtonsRow.defaultRadius
                        topRightRadius: isSelected ? filterButtonsRow.selectedRadius : filterButtonsRow.defaultRadius
                        bottomRightRadius: isSelected ? filterButtonsRow.selectedRadius : filterButtonsRow.defaultRadius

                        scale: mouseFilterAll.pressed ? 0.96 : 1.0
                        Behavior on scale { enabled: Config.animDuration > 0; NumberAnimation { duration: 100 } }

                        Text {
                            anchors.centerIn: parent
                            text: "All"
                            font.family: Config.theme.font
                            font.pixelSize: 12
                            font.weight: btnFilterAll.isSelected ? Font.DemiBold : Font.Normal
                            color: btnFilterAll.isSelected ? Styling.srItem("primary") : (mouseFilterAll.containsMouse ? Colors.overBackground : Colors.overSurfaceVariant)
                        }

                        MouseArea {
                            id: mouseFilterAll
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: bluetoothWindow.activeFilter = "all"
                        }
                    }

                    // [ Connected ] Button
                    StyledRect {
                        id: btnFilterConnected
                        Layout.preferredWidth: 88
                        Layout.preferredHeight: 36
                        readonly property bool isSelected: bluetoothWindow.activeFilter === "connected"
                        variant: isSelected ? "primary" : (mouseFilterConn.containsMouse ? "focus" : "common")

                        topLeftRadius: isSelected ? filterButtonsRow.selectedRadius : filterButtonsRow.defaultRadius
                        bottomLeftRadius: isSelected ? filterButtonsRow.selectedRadius : filterButtonsRow.defaultRadius
                        topRightRadius: isSelected ? filterButtonsRow.selectedRadius : filterButtonsRow.defaultRadius
                        bottomRightRadius: isSelected ? filterButtonsRow.selectedRadius : filterButtonsRow.defaultRadius

                        scale: mouseFilterConn.pressed ? 0.96 : 1.0
                        Behavior on scale { enabled: Config.animDuration > 0; NumberAnimation { duration: 100 } }

                        Text {
                            anchors.centerIn: parent
                            text: "Connected"
                            font.family: Config.theme.font
                            font.pixelSize: 12
                            font.weight: btnFilterConnected.isSelected ? Font.DemiBold : Font.Normal
                            color: btnFilterConnected.isSelected ? Styling.srItem("primary") : (mouseFilterConn.containsMouse ? Colors.overBackground : Colors.overSurfaceVariant)
                        }

                        MouseArea {
                            id: mouseFilterConn
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: bluetoothWindow.activeFilter = "connected"
                        }
                    }

                    // [ Paired ] Button
                    StyledRect {
                        id: btnFilterPaired
                        Layout.preferredWidth: 68
                        Layout.preferredHeight: 36
                        readonly property bool isSelected: bluetoothWindow.activeFilter === "paired"
                        variant: isSelected ? "primary" : (mouseFilterPaired.containsMouse ? "focus" : "common")

                        topLeftRadius: isSelected ? filterButtonsRow.selectedRadius : filterButtonsRow.defaultRadius
                        bottomLeftRadius: isSelected ? filterButtonsRow.selectedRadius : filterButtonsRow.defaultRadius
                        topRightRadius: filterButtonsRow.defaultRadius
                        bottomRightRadius: filterButtonsRow.defaultRadius

                        scale: mouseFilterPaired.pressed ? 0.96 : 1.0
                        Behavior on scale { enabled: Config.animDuration > 0; NumberAnimation { duration: 100 } }

                        Text {
                            anchors.centerIn: parent
                            text: "Paired"
                            font.family: Config.theme.font
                            font.pixelSize: 12
                            font.weight: btnFilterPaired.isSelected ? Font.DemiBold : Font.Normal
                            color: btnFilterPaired.isSelected ? Styling.srItem("primary") : (mouseFilterPaired.containsMouse ? Colors.overBackground : Colors.overSurfaceVariant)
                        }

                        MouseArea {
                            id: mouseFilterPaired
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: bluetoothWindow.activeFilter = "paired"
                        }
                    }
                }

                // Options Button ⚙️
                StyledRect {
                    id: btnOptionsRect
                    Layout.preferredWidth: 36
                    Layout.preferredHeight: 36
                    Layout.alignment: Qt.AlignVCenter
                    variant: (mouseOptions.containsMouse || optionsPopup.visible) ? "focus" : "common"
                    radius: Styling.radius(0)

                    scale: mouseOptions.pressed ? 0.95 : 1.0
                    Behavior on scale { enabled: Config.animDuration > 0; NumberAnimation { duration: 100 } }

                    Text {
                        anchors.centerIn: parent
                        text: "⚙️"
                        font.pixelSize: 14
                    }

                    MouseArea {
                        id: mouseOptions
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (optionsPopup.visible) {
                                optionsPopup.close();
                            } else {
                                optionsPopup.open();
                            }
                        }
                    }

                    StyledToolTip {
                        visible: mouseOptions.containsMouse && !optionsPopup.visible
                        tooltipText: "Options & Sorting"
                    }

                    Popup {
                        id: optionsPopup
                        y: btnOptionsRect.height + 6
                        x: btnOptionsRect.width - width
                        width: 210
                        padding: 6
                        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutsideParent
                        modal: false
                        focus: true

                        background: StyledRect {
                            anchors.fill: parent
                            variant: "popup"
                            radius: Styling.radius(-2)
                        }

                        contentItem: ColumnLayout {
                            spacing: 3

                            // Hide Unnamed Devices item
                            StyledRect {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 30
                                radius: Styling.radius(-4)
                                variant: unnamedMouse.containsMouse ? "primary" : "transparent"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    Text {
                                        text: bluetoothWindow.hideUnnamed ? "✓" : " "
                                        font.family: Config.theme.font
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                        color: unnamedMouse.containsMouse ? Styling.srItem("primary") : Colors.primary
                                        Layout.preferredWidth: 14
                                    }

                                    Text {
                                        text: "Hide Unnamed Devices"
                                        font.family: Config.theme.font
                                        font.pixelSize: 12
                                        color: unnamedMouse.containsMouse ? Styling.srItem("primary") : Colors.overBackground
                                        Layout.fillWidth: true
                                    }
                                }

                                MouseArea {
                                    id: unnamedMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        bluetoothWindow.hideUnnamed = !bluetoothWindow.hideUnnamed;
                                    }
                                }
                            }

                            // Separator
                            Rectangle {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 1
                                color: Colors.surfaceBright
                                opacity: 0.6
                                Layout.topMargin: 2
                                Layout.bottomMargin: 2
                            }

                            // Sort: Default
                            StyledRect {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 30
                                radius: Styling.radius(-4)
                                variant: sortDefMouse.containsMouse ? "primary" : "transparent"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    Text {
                                        text: bluetoothWindow.sortBy === "default" ? "✓" : " "
                                        font.family: Config.theme.font
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                        color: sortDefMouse.containsMouse ? Styling.srItem("primary") : Colors.primary
                                        Layout.preferredWidth: 14
                                    }

                                    Text {
                                        text: "Sort: Default"
                                        font.family: Config.theme.font
                                        font.pixelSize: 12
                                        color: sortDefMouse.containsMouse ? Styling.srItem("primary") : Colors.overBackground
                                        Layout.fillWidth: true
                                    }
                                }

                                MouseArea {
                                    id: sortDefMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        bluetoothWindow.sortBy = "default";
                                        optionsPopup.close();
                                    }
                                }
                            }

                            // Sort: Signal Strength (RSSI)
                            StyledRect {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 30
                                radius: Styling.radius(-4)
                                variant: sortRssiMouse.containsMouse ? "primary" : "transparent"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    Text {
                                        text: bluetoothWindow.sortBy === "rssi" ? "✓" : " "
                                        font.family: Config.theme.font
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                        color: sortRssiMouse.containsMouse ? Styling.srItem("primary") : Colors.primary
                                        Layout.preferredWidth: 14
                                    }

                                    Text {
                                        text: "Sort: Signal (RSSI)"
                                        font.family: Config.theme.font
                                        font.pixelSize: 12
                                        color: sortRssiMouse.containsMouse ? Styling.srItem("primary") : Colors.overBackground
                                        Layout.fillWidth: true
                                    }
                                }

                                MouseArea {
                                    id: sortRssiMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        bluetoothWindow.sortBy = "rssi";
                                        optionsPopup.close();
                                    }
                                }
                            }

                            // Sort: Name (A-Z)
                            StyledRect {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 30
                                radius: Styling.radius(-4)
                                variant: sortNameMouse.containsMouse ? "primary" : "transparent"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    Text {
                                        text: bluetoothWindow.sortBy === "name" ? "✓" : " "
                                        font.family: Config.theme.font
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                        color: sortNameMouse.containsMouse ? Styling.srItem("primary") : Colors.primary
                                        Layout.preferredWidth: 14
                                    }

                                    Text {
                                        text: "Sort: Name (A-Z)"
                                        font.family: Config.theme.font
                                        font.pixelSize: 12
                                        color: sortNameMouse.containsMouse ? Styling.srItem("primary") : Colors.overBackground
                                        Layout.fillWidth: true
                                    }
                                }

                                MouseArea {
                                    id: sortNameMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        bluetoothWindow.sortBy = "name";
                                        optionsPopup.close();
                                    }
                                }
                            }
                        }
                    }
                }

                // Refresh / Scan Button 🔄
                StyledRect {
                    id: btnScanRect
                    Layout.preferredWidth: 36
                    Layout.preferredHeight: 36
                    Layout.alignment: Qt.AlignVCenter
                    variant: BluetoothService.discovering ? "primary" : (mouseScan.containsMouse ? "focus" : "common")
                    radius: Styling.radius(0)

                    scale: mouseScan.pressed ? 0.95 : 1.0
                    Behavior on scale { enabled: Config.animDuration > 0; NumberAnimation { duration: 100 } }

                    Text {
                        id: scanIconText
                        anchors.centerIn: parent
                        text: Icons.sync || "🔄"
                        font.family: Icons.font
                        font.pixelSize: 16
                        color: BluetoothService.discovering ? Styling.srItem("primary") : (mouseScan.containsMouse ? Colors.overBackground : Colors.overSurfaceVariant)

                        RotationAnimation on rotation {
                            running: BluetoothService.discovering
                            from: 0
                            to: 360
                            duration: 1000
                            loops: Animation.Infinite
                        }
                    }

                    MouseArea {
                        id: mouseScan
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (BluetoothService.discovering) {
                                BluetoothService.stopDiscovery();
                            } else {
                                BluetoothService.startDiscovery();
                            }
                        }
                    }

                    StyledToolTip {
                        visible: mouseScan.containsMouse
                        tooltipText: BluetoothService.discovering ? "Stop scanning" : "Scan for nearby devices"
                    }
                }
            }

            // ==================== 4. DEVICE LIST ====================
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                ListView {
                    id: deviceListView
                    anchors.fill: parent
                    anchors.leftMargin: 18
                    anchors.rightMargin: 18
                    anchors.topMargin: 6
                    anchors.bottomMargin: 18
                    spacing: 8
                    clip: true
                    reuseItems: false

                    ScrollBar.vertical: ScrollBar {
                        id: ambxstScrollBar
                        policy: ScrollBar.AsNeeded
                        implicitWidth: 4
                        visible: ambxstScrollBar.size < 1.0 && ambxstScrollBar.size > 0
                        opacity: ambxstScrollBar.visible ? 1.0 : 0.0

                        Behavior on opacity {
                            enabled: Config.animDuration > 0
                            NumberAnimation { duration: 150 }
                        }

                        background: Rectangle {
                            color: "transparent"
                        }

                        contentItem: Rectangle {
                            radius: 9999
                            color: ambxstScrollBar.pressed ? Styling.srItem("overprimary") : (ambxstScrollBar.hovered ? Colors.primary : Colors.surfaceVariant)
                            opacity: ambxstScrollBar.hovered || ambxstScrollBar.pressed ? 1.0 : 0.6

                            Behavior on color {
                                enabled: Config.animDuration > 0
                                ColorAnimation { duration: 120 }
                            }
                        }
                    }

                    model: {
                        if (!BluetoothService.enabled) return [];
                        const dLen = BluetoothService.devices.length;
                        let raw = (BluetoothService.friendlyDeviceList && BluetoothService.friendlyDeviceList.length > 0)
                            ? BluetoothService.friendlyDeviceList
                            : (BluetoothService.devices || []);
                        const q = bluetoothWindow.searchText.trim().toLowerCase();
                        const filter = bluetoothWindow.activeFilter;

                        let filtered = raw.filter(device => {
                            if (!device) return false;
                            if (bluetoothWindow.hideUnnamed && (!device.name || device.name === "Unknown")) return false;
                            if (filter === "connected" && !device.connected) return false;
                            if (filter === "paired" && !device.paired) return false;

                            if (q !== "") {
                                const name = (device.displayName || "").toLowerCase();
                                const addr = (device.address || "").toLowerCase();
                                if (name.indexOf(q) === -1 && addr.indexOf(q) === -1) {
                                    return false;
                                }
                            }
                            return true;
                        });

                        if (bluetoothWindow.sortBy === "name") {
                            filtered.sort((a, b) => (a.displayName || "").localeCompare(b.displayName || ""));
                        } else if (bluetoothWindow.sortBy === "rssi") {
                            filtered.sort((a, b) => {
                                const rA = parseInt(a.rssi) || -999;
                                const rB = parseInt(b.rssi) || -999;
                                return rB - rA;
                            });
                        }

                        return filtered;
                    }

                    delegate: Item {
                        id: cardDelegate
                        required property var modelData
                        required property int index

                        readonly property bool isOpen: bluetoothWindow.openedDeviceAddress === modelData.address
                        readonly property bool isConnected: modelData.connected

                        readonly property var deviceActions: {
                            const list = [];
                            if (cardDelegate.modelData.supportsFileTransfer) {
                                list.push({
                                    id: "send_file",
                                    text: "Send File",
                                    icon: Icons.paperPlane || Icons.file,
                                    enabled: cardDelegate.isConnected,
                                    disabledTooltip: "Device must be connected to send files",
                                    tooltip: "Send file via Bluetooth OBEX",
                                    action: function() { cardDelegate.modelData.sendFile(); }
                                });
                            }
                            list.push({
                                id: "rename",
                                text: "Rename",
                                icon: Icons.edit,
                                enabled: true,
                                tooltip: "Rename device alias",
                                action: function() {
                                    bluetoothWindow.renamingDevice = cardDelegate.modelData;
                                    bluetoothWindow.renameInputText = cardDelegate.modelData.displayName;
                                }
                            });
                            list.push({
                                id: "info",
                                text: "Show Info",
                                icon: Icons.info,
                                enabled: true,
                                tooltip: "View technical specs and UUIDs",
                                action: function() {
                                    bluetoothWindow.selectedInfoDevice = cardDelegate.modelData;
                                }
                            });
                            list.push({
                                id: "trust",
                                text: cardDelegate.modelData.trusted ? "Untrust" : "Trust",
                                icon: cardDelegate.modelData.trusted ? Icons.shieldCheck : Icons.shield,
                                enabled: true,
                                tooltip: cardDelegate.modelData.trusted ? "Remove trusted status" : "Trust this device",
                                action: function() {
                                    cardDelegate.modelData.toggleTrust();
                                }
                            });
                            list.push({
                                id: "block",
                                text: cardDelegate.modelData.blocked ? "Unblock" : "Block",
                                icon: Icons.minusCircle,
                                enabled: true,
                                tooltip: cardDelegate.modelData.blocked ? "Unblock device" : "Prevent connections from device",
                                action: function() {
                                    cardDelegate.modelData.toggleBlock();
                                }
                            });
                            return list;
                        }

                        width: deviceListView.width - (ambxstScrollBar.visible ? 10 : 0)
                        Behavior on width { enabled: Config.animDuration > 0; NumberAnimation { duration: 150 } }
                        height: cardColumn.implicitHeight
                        implicitHeight: cardColumn.implicitHeight

                        StyledRect {
                            id: cardInner
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: parent.height
                            variant: cardDelegate.isConnected ? "focus" : "common"
                            radius: Styling.radius(-2)
                            enableBorder: true

                            ColumnLayout {
                                id: cardColumn
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.leftMargin: 14
                                anchors.rightMargin: 14
                                anchors.top: parent.top
                                spacing: 0

                                // Top row
                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 56
                                    spacing: 12

                                    // Device Avatar
                                    StyledRect {
                                        Layout.preferredWidth: 40
                                        Layout.preferredHeight: 40
                                        Layout.alignment: Qt.AlignVCenter
                                        radius: Styling.radius(-2)
                                        variant: cardDelegate.isConnected ? "primary" : "surface"

                                        Text {
                                            anchors.centerIn: parent
                                            text: {
                                                const ic = (cardDelegate.modelData.icon || "").toLowerCase();
                                                if (ic.includes("audio") || ic.includes("headset") || ic.includes("headphones")) return Icons.headphones || "🎧";
                                                if (ic.includes("phone")) return Icons.phone || "📱";
                                                if (ic.includes("gamepad") || ic.includes("input-gaming")) return Icons.gamepad || "🎮";
                                                return Icons.bluetooth || "🎧";
                                            }
                                            font.family: Icons.font
                                            font.pixelSize: 18
                                            color: cardDelegate.isConnected ? Styling.srItem("primary") : Colors.overSurfaceVariant
                                        }
                                    }

                                    // Device Information
                                    ColumnLayout {
                                        Layout.alignment: Qt.AlignVCenter
                                        spacing: 3

                                        RowLayout {
                                            spacing: 6

                                            Text {
                                                text: cardDelegate.modelData.displayName
                                                font.family: Config.theme.font
                                                font.pixelSize: 13
                                                font.weight: Font.Medium
                                                color: Colors.overBackground
                                                elide: Text.ElideRight
                                                Layout.maximumWidth: 280
                                            }

                                            // Trust Shield Icon
                                            Text {
                                                visible: cardDelegate.modelData.trusted
                                                text: Icons.shieldCheck || "🛡️"
                                                font.family: Icons.font
                                                font.pixelSize: 12
                                                color: Colors.primary
                                                opacity: 0.85
                                            }

                                            // Signal strength RSSI indicator
                                            StyledRect {
                                                visible: cardDelegate.modelData.rssi !== "" && cardDelegate.isConnected
                                                Layout.preferredHeight: 18
                                                Layout.preferredWidth: rssiLabel.implicitWidth + 10
                                                variant: "focus"
                                                radius: 4

                                                Text {
                                                    id: rssiLabel
                                                    anchors.centerIn: parent
                                                    text: cardDelegate.modelData.rssi
                                                    font.family: Config.theme.monoFont || "monospace"
                                                    font.pixelSize: 10
                                                    color: Colors.overSurfaceVariant
                                                }
                                            }
                                        }

                                        // Subtitle row
                                        RowLayout {
                                            spacing: 6

                                            Text {
                                                text: {
                                                    if (cardDelegate.modelData.connecting) return "Connecting...";
                                                    if (cardDelegate.modelData.lastError) return cardDelegate.modelData.lastError;
                                                    if (cardDelegate.isConnected) return "Connected";
                                                    return cardDelegate.modelData.paired ? "Paired" : "Available";
                                                }
                                                font.family: Config.theme.font
                                                font.pixelSize: 12
                                                font.weight: (cardDelegate.isConnected || cardDelegate.modelData.connecting) ? Font.Medium : Font.Normal
                                                color: cardDelegate.modelData.connecting
                                                    ? Colors.primary
                                                    : (cardDelegate.modelData.lastError
                                                        ? Colors.error
                                                        : (cardDelegate.isConnected ? Colors.green : Colors.overSurfaceVariant))
                                                elide: Text.ElideRight
                                                Layout.maximumWidth: 220
                                            }

                                            Text {
                                                text: "•"
                                                font.pixelSize: 10
                                                color: Colors.overSurfaceVariant
                                                opacity: 0.5
                                            }

                                            // Battery percentage (only when connected)
                                            RowLayout {
                                                visible: cardDelegate.modelData.batteryAvailable && cardDelegate.isConnected
                                                spacing: 3

                                                Text {
                                                    text: "🔋"
                                                    font.pixelSize: 11
                                                }
                                                Text {
                                                    text: `${cardDelegate.modelData.battery}%`
                                                    font.family: Config.theme.font
                                                    font.pixelSize: 11
                                                    font.weight: Font.Medium
                                                    color: Colors.green
                                                }

                                                Text {
                                                    text: "•"
                                                    font.pixelSize: 10
                                                    color: Colors.overSurfaceVariant
                                                    opacity: 0.5
                                                }
                                            }

                                            Text {
                                                text: cardDelegate.modelData.address
                                                font.family: Config.theme.monoFont || "monospace"
                                                font.pixelSize: 11
                                                color: Colors.overSurfaceVariant
                                                opacity: 0.7
                                            }
                                        }
                                    }

                                    // Flexible Spacer: pushes Action Buttons to the right edge!
                                    Item {
                                        Layout.fillWidth: true
                                    }

                                    // Action Buttons (Connect / Disconnect + Expand Caret)
                                    RowLayout {
                                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                                        spacing: 8

                                        // Connect / Disconnect button
                                        StyledRect {
                                            id: btnActionRect
                                            Layout.preferredHeight: 32
                                            Layout.preferredWidth: Math.max(88, btnActionText.implicitWidth + 24)
                                            radius: Styling.radius(-2)
                                            variant: cardDelegate.modelData.connecting
                                                ? "focus"
                                                : (cardDelegate.isConnected
                                                    ? (actionMouse.containsMouse ? "error" : "common")
                                                    : (actionMouse.containsMouse ? "primaryfocus" : "primary"))

                                            scale: (actionMouse.pressed && !cardDelegate.modelData.connecting) ? 0.96 : 1.0
                                            Behavior on scale { enabled: Config.animDuration > 0; NumberAnimation { duration: 100 } }

                                            Text {
                                                id: btnActionText
                                                anchors.centerIn: parent
                                                text: cardDelegate.modelData.connecting ? (cardDelegate.modelData.stoppingConnection ? "Stopping..." : "Stop") : (cardDelegate.isConnected ? "Disconnect" : "Connect")
                                                font.family: Config.theme.font
                                                font.pixelSize: 12
                                                font.weight: cardDelegate.isConnected ? Font.Normal : Font.DemiBold
                                                color: cardDelegate.modelData.connecting
                                                    ? Colors.overSurfaceVariant
                                                    : (cardDelegate.isConnected
                                                        ? (actionMouse.containsMouse ? Styling.srItem("error") : Colors.overBackground)
                                                        : Styling.srItem("primary"))
                                            }

                                            MouseArea {
                                                id: actionMouse
                                                anchors.fill: parent
                                                hoverEnabled: !cardDelegate.modelData.stoppingConnection
                                                cursorShape: cardDelegate.modelData.stoppingConnection ? Qt.ArrowCursor : Qt.PointingHandCursor
                                                enabled: !cardDelegate.modelData.stoppingConnection
                                                onClicked: {
                                                    if (cardDelegate.modelData.connecting) {
                                                        cardDelegate.modelData.stopConnecting();
                                                    } else if (cardDelegate.isConnected) {
                                                        cardDelegate.modelData.disconnect();
                                                    } else {
                                                        cardDelegate.modelData.connect();
                                                    }
                                                }
                                            }
                                        }

                                        // Expand caret button
                                        StyledRect {
                                            id: caretRect
                                            Layout.preferredWidth: 32
                                            Layout.preferredHeight: 32
                                            radius: Styling.radius(-2)
                                            variant: caretMouse.containsMouse
                                                ? "primary"
                                                : (cardDelegate.isConnected ? "common" : "focus")

                                            scale: caretMouse.pressed ? 0.95 : 1.0
                                            Behavior on scale { enabled: Config.animDuration > 0; NumberAnimation { duration: 100 } }

                                            Text {
                                                anchors.centerIn: parent
                                                text: Icons.caretDown
                                                font.family: Icons.font
                                                font.pixelSize: 18
                                                color: caretMouse.containsMouse
                                                    ? Styling.srItem("primary")
                                                    : (cardDelegate.isOpen ? Colors.primary : Colors.overSurfaceVariant)
                                                rotation: cardDelegate.isOpen ? 180 : 0

                                                Behavior on rotation {
                                                    enabled: Config.animDuration > 0
                                                    NumberAnimation { duration: 200; easing.type: Easing.OutQuart }
                                                }
                                            }

                                            MouseArea {
                                                id: caretMouse
                                                anchors.fill: parent
                                                hoverEnabled: true
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (cardDelegate.isOpen) {
                                                        bluetoothWindow.openedDeviceAddress = "";
                                                    } else {
                                                        bluetoothWindow.openedDeviceAddress = cardDelegate.modelData.address;
                                                        if (cardDelegate.isConnected) {
                                                            cardDelegate.modelData.updateCodecs();
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // Card Drawer (Expanded area)
                                Item {
                                    id: drawerContainer
                                    Layout.fillWidth: true
                                    visible: cardDelegate.isOpen
                                    Layout.preferredHeight: cardDelegate.isOpen ? (drawerColumn.implicitHeight + 28) : 0
                                    implicitHeight: Layout.preferredHeight
                                    clip: true

                                    ColumnLayout {
                                        id: drawerColumn
                                        anchors.left: parent.left
                                        anchors.right: parent.right
                                        anchors.top: parent.top
                                        anchors.margins: 14
                                        spacing: 10

                                        // Audio Codec Selector strip (only for supported codecs on connected audio devices)
                                        RowLayout {
                                            id: codecSelectorRow
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 26
                                            spacing: 4
                                            visible: cardDelegate.isConnected && (cardDelegate.modelData.supportedCodecs || []).length > 0

                                            readonly property real defaultRadius: Styling.radius(-4)
                                            readonly property real selectedRadius: Styling.radius(-4) / 2
                                            readonly property string effectiveActiveCodec: cardDelegate.modelData.pendingCodec || cardDelegate.modelData.activeCodec
                                            readonly property int totalCodecs: (cardDelegate.modelData.supportedCodecs || []).length

                                            Text {
                                                text: "Audio Codec:"
                                                font.family: Config.theme.font
                                                font.pixelSize: 12
                                                font.weight: Font.Medium
                                                color: Colors.overSurfaceVariant
                                                Layout.alignment: Qt.AlignVCenter
                                                Layout.rightMargin: 4
                                            }

                                            Repeater {
                                                model: cardDelegate.modelData.supportedCodecs || []

                                                delegate: StyledRect {
                                                    id: codecPill
                                                    required property var modelData
                                                    required property int index

                                                    readonly property bool isSelected: (codecSelectorRow.effectiveActiveCodec === codecPill.modelData.key) || (codecSelectorRow.effectiveActiveCodec === "" && modelData.active)
                                                    readonly property bool isFirst: index === 0
                                                    readonly property bool isLast: index === (codecSelectorRow.totalCodecs - 1)

                                                    Layout.preferredHeight: 26
                                                    Layout.minimumHeight: 26
                                                    Layout.maximumHeight: 26
                                                    Layout.fillHeight: false
                                                    implicitHeight: 26
                                                    Layout.alignment: Qt.AlignVCenter

                                                    Layout.preferredWidth: codecLabel.implicitWidth + 18
                                                    Behavior on Layout.preferredWidth { enabled: Config.animDuration > 0; NumberAnimation { duration: 120; easing.type: Easing.OutQuart } }

                                                    variant: isSelected ? "primary" : (cMouse.containsMouse ? "primary" : (cardDelegate.isConnected ? "common" : "focus"))

                                                    topLeftRadius: isSelected ? (isFirst ? codecSelectorRow.defaultRadius : codecSelectorRow.selectedRadius) : codecSelectorRow.defaultRadius
                                                    bottomLeftRadius: isSelected ? (isFirst ? codecSelectorRow.defaultRadius : codecSelectorRow.selectedRadius) : codecSelectorRow.defaultRadius
                                                    topRightRadius: isSelected ? (isLast ? codecSelectorRow.defaultRadius : codecSelectorRow.selectedRadius) : codecSelectorRow.defaultRadius
                                                    bottomRightRadius: isSelected ? (isLast ? codecSelectorRow.defaultRadius : codecSelectorRow.selectedRadius) : codecSelectorRow.defaultRadius

                                                    Behavior on topLeftRadius { enabled: Config.animDuration > 0; NumberAnimation { duration: 150; easing.type: Easing.OutQuart } }
                                                    Behavior on bottomLeftRadius { enabled: Config.animDuration > 0; NumberAnimation { duration: 150; easing.type: Easing.OutQuart } }
                                                    Behavior on topRightRadius { enabled: Config.animDuration > 0; NumberAnimation { duration: 150; easing.type: Easing.OutQuart } }
                                                    Behavior on bottomRightRadius { enabled: Config.animDuration > 0; NumberAnimation { duration: 150; easing.type: Easing.OutQuart } }

                                                    scale: cMouse.pressed ? 0.95 : 1.0
                                                    Behavior on scale { enabled: Config.animDuration > 0; NumberAnimation { duration: 100 } }

                                                    Text {
                                                        id: codecLabel
                                                        anchors.centerIn: parent
                                                        text: codecPill.modelData.label
                                                        font.family: Config.theme.font
                                                        font.pixelSize: 11
                                                        font.weight: codecPill.isSelected ? Font.DemiBold : Font.Normal
                                                        color: (codecPill.isSelected || cMouse.containsMouse) ? Styling.srItem("primary") : Colors.overSurfaceVariant
                                                    }

                                                    MouseArea {
                                                        id: cMouse
                                                        anchors.fill: parent
                                                        hoverEnabled: true
                                                        cursorShape: Qt.PointingHandCursor
                                                        onClicked: {
                                                            cardDelegate.modelData.setCodec(codecPill.modelData.key);
                                                        }
                                                    }

                                                    StyledToolTip {
                                                        visible: cMouse.containsMouse
                                                        tooltipText: codecPill.isSelected ? `Active Codec: ${codecPill.modelData.label}` : `Switch to ${codecPill.modelData.label}`
                                                    }
                                                }
                                            }
                                        }

                                        // Technical Meta strip
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 16

                                            Text {
                                                text: `MAC: <strong>${cardDelegate.modelData.address}</strong>`
                                                textFormat: Text.RichText
                                                font.family: Config.theme.font
                                                font.pixelSize: 11
                                                color: Colors.overSurfaceVariant
                                            }

                                            Text {
                                                text: `Class: <strong>${cardDelegate.modelData.devClass || "Unknown"}</strong>`
                                                textFormat: Text.RichText
                                                font.family: Config.theme.font
                                                font.pixelSize: 11
                                                color: Colors.overSurfaceVariant
                                            }

                                            Text {
                                                text: `Trusted: <strong>${cardDelegate.modelData.trusted ? "Yes" : "No"}</strong>`
                                                textFormat: Text.RichText
                                                font.family: Config.theme.font
                                                font.pixelSize: 11
                                                color: Colors.overSurfaceVariant
                                            }
                                        }

                                        // Actions Strip with Elastic Sliding Highlight (Ambxst Topbar Reference)
                                        Item {
                                            id: actionsStrip
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 30

                                            property int hoveredIndex: -1
                                            property Item currentHoveredItem: (hoveredIndex >= 0 && hoveredIndex < actionsRepeater.count) ? actionsRepeater.itemAt(hoveredIndex) : null

                                            // Target values relative to actionsStrip
                                            property real tx: currentHoveredItem ? currentHoveredItem.x : 0
                                            property real ty: currentHoveredItem ? currentHoveredItem.y : 0
                                            property real tw: currentHoveredItem ? currentHoveredItem.width : 0
                                            property real th: currentHoveredItem ? currentHoveredItem.height : 28

                                            // Tracker 1 (Fast / Lead)
                                            property real t1x: tx
                                            property real t1w: tw

                                            Behavior on t1x {
                                                enabled: Config.animDuration > 0
                                                NumberAnimation {
                                                    duration: Math.max(Config.animDuration / 3, 70)
                                                    easing.type: Easing.OutSine
                                                }
                                            }
                                            Behavior on t1w {
                                                enabled: Config.animDuration > 0
                                                NumberAnimation {
                                                    duration: Math.max(Config.animDuration / 3, 70)
                                                    easing.type: Easing.OutSine
                                                }
                                            }

                                            // Tracker 2 (Slow / Follow)
                                            property real t2x: tx
                                            property real t2w: tw

                                            Behavior on t2x {
                                                enabled: Config.animDuration > 0
                                                NumberAnimation {
                                                    duration: Math.max(Config.animDuration, 180)
                                                    easing.type: Easing.OutSine
                                                }
                                            }
                                            Behavior on t2w {
                                                enabled: Config.animDuration > 0
                                                NumberAnimation {
                                                    duration: Math.max(Config.animDuration, 180)
                                                    easing.type: Easing.OutSine
                                                }
                                            }

                                            // Elastic Sliding Highlight (Ambxst PowerMenu & Topbar Reference)
                                            StyledRect {
                                                id: actionHighlight
                                                z: 0
                                                variant: "primary"
                                                radius: Styling.radius(-4)
                                                visible: opacity > 0
                                                opacity: actionsStrip.hoveredIndex >= 0 ? 1.0 : 0.0

                                                Behavior on opacity {
                                                    enabled: Config.animDuration > 0
                                                    NumberAnimation { duration: 120; easing.type: Easing.OutQuart }
                                                }

                                                x: Math.min(actionsStrip.t1x, actionsStrip.t2x)
                                                y: actionsStrip.ty
                                                width: Math.max(actionsStrip.t1x + actionsStrip.t1w, actionsStrip.t2x + actionsStrip.t2w) - Math.min(actionsStrip.t1x, actionsStrip.t2x)
                                                height: actionsStrip.th
                                            }

                                            // Left actions row (filtered per device capabilities)
                                            Row {
                                                id: actionsRow
                                                anchors.left: parent.left
                                                anchors.verticalCenter: parent.verticalCenter
                                                spacing: 4
                                                z: 1

                                                Repeater {
                                                    id: actionsRepeater
                                                    model: cardDelegate.deviceActions

                                                    delegate: Item {
                                                        id: actionItem
                                                        required property var modelData
                                                        required property int index

                                                        readonly property bool isHovered: actionsStrip.hoveredIndex === index
                                                        readonly property bool isItemEnabled: modelData.enabled !== false

                                                        width: actionContent.implicitWidth + 20
                                                        height: 28

                                                        RowLayout {
                                                            id: actionContent
                                                            anchors.centerIn: parent
                                                            spacing: 5
                                                            opacity: actionItem.isItemEnabled ? 1.0 : 0.4

                                                            Text {
                                                                text: actionItem.modelData.icon || ""
                                                                font.family: Icons.font
                                                                font.pixelSize: 12
                                                                color: actionItem.isHovered ? Styling.srItem("primary") : Colors.overSurfaceVariant
                                                                Layout.alignment: Qt.AlignVCenter

                                                                Behavior on color {
                                                                    enabled: Config.animDuration > 0
                                                                    ColorAnimation { duration: 120 }
                                                                }
                                                            }

                                                            Text {
                                                                text: actionItem.modelData.text
                                                                font.family: Config.theme.font
                                                                font.pixelSize: 12
                                                                font.weight: actionItem.isHovered ? Font.Medium : Font.Normal
                                                                color: actionItem.isHovered ? Styling.srItem("primary") : Colors.overSurfaceVariant
                                                                Layout.alignment: Qt.AlignVCenter

                                                                Behavior on color {
                                                                    enabled: Config.animDuration > 0
                                                                    ColorAnimation { duration: 120 }
                                                                }
                                                            }
                                                        }

                                                        scale: actionMouse.pressed && actionItem.isItemEnabled ? 0.95 : 1.0
                                                        Behavior on scale { enabled: Config.animDuration > 0; NumberAnimation { duration: 100 } }

                                                        MouseArea {
                                                            id: actionMouse
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: actionItem.isItemEnabled ? Qt.PointingHandCursor : Qt.ForbiddenCursor

                                                            onEntered: {
                                                                actionsStrip.hoveredIndex = actionItem.index;
                                                            }
                                                            onExited: {
                                                                if (actionsStrip.hoveredIndex === actionItem.index) {
                                                                    actionsStrip.hoveredIndex = -1;
                                                                }
                                                            }
                                                            onClicked: {
                                                                if (actionItem.isItemEnabled && actionItem.modelData.action) {
                                                                    actionItem.modelData.action();
                                                                }
                                                            }
                                                        }

                                                        StyledToolTip {
                                                            visible: actionMouse.containsMouse
                                                            tooltipText: actionItem.isItemEnabled ? (actionItem.modelData.tooltip || "") : (actionItem.modelData.disabledTooltip || "")
                                                        }
                                                    }
                                                }
                                            }

                                            // Forget Device Button (Far right red destructive button)
                                            StyledRect {
                                                id: btnForgetRect
                                                anchors.right: parent.right
                                                anchors.verticalCenter: parent.verticalCenter
                                                height: 28
                                                width: fgRow.implicitWidth + 18
                                                radius: Styling.radius(-4)
                                                variant: forgetMouse.containsMouse ? "error" : (cardDelegate.isConnected ? "common" : "focus")

                                                scale: forgetMouse.pressed ? 0.95 : 1.0
                                                Behavior on scale { enabled: Config.animDuration > 0; NumberAnimation { duration: 100 } }

                                                RowLayout {
                                                    id: fgRow
                                                    anchors.centerIn: parent
                                                    spacing: 5

                                                    Text {
                                                        text: Icons.trash
                                                        font.family: Icons.font
                                                        font.pixelSize: 12
                                                        color: forgetMouse.containsMouse ? Styling.srItem("error") : Colors.error
                                                        Layout.alignment: Qt.AlignVCenter
                                                    }

                                                    Text {
                                                        text: "Forget Device"
                                                        font.family: Config.theme.font
                                                        font.pixelSize: 12
                                                        font.weight: Font.Medium
                                                        color: forgetMouse.containsMouse ? Styling.srItem("error") : Colors.error
                                                        Layout.alignment: Qt.AlignVCenter
                                                    }
                                                }

                                                MouseArea {
                                                    id: forgetMouse
                                                    anchors.fill: parent
                                                    hoverEnabled: true
                                                    cursorShape: Qt.PointingHandCursor
                                                    onClicked: cardDelegate.modelData.forget()
                                                }

                                                StyledToolTip {
                                                    visible: forgetMouse.containsMouse
                                                    tooltipText: "Unpair and forget this device"
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }

                // Empty State
                Text {
                    anchors.centerIn: parent
                    visible: deviceListView.count === 0
                    text: {
                        if (!BluetoothService.enabled) return "Bluetooth is turned off";
                        if (BluetoothService.discovering) return "Searching for nearby devices...";
                        if (bluetoothWindow.searchText !== "") return `No devices matching "${bluetoothWindow.searchText}"`;
                        return "No devices found";
                    }
                    font.family: Config.theme.font
                    font.pixelSize: 14
                    color: Colors.overSurfaceVariant
                }
            }
        }

        // ==================== 5. TECHNICAL DIAGNOSTIC INSPECTOR MODAL ====================
        Item {
            anchors.fill: parent
            visible: bluetoothWindow.selectedInfoDevice !== null
            z: 99

            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0, 0, 0, 0.72)

                MouseArea {
                    anchors.fill: parent
                    onClicked: bluetoothWindow.selectedInfoDevice = null
                }
            }

            StyledRect {
                id: infoModalBox
                anchors.centerIn: parent
                width: 480
                implicitHeight: modalColumn.implicitHeight + 24
                radius: Styling.radius(-2)
                variant: "bg"
                enableBorder: true

                ColumnLayout {
                    id: modalColumn
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 16
                    spacing: 12

                    // Modal Header
                    RowLayout {
                        Layout.fillWidth: true

                        Text {
                            text: `${bluetoothWindow.selectedInfoDevice?.displayName || "Device"} — Diagnostic Info`
                            font.family: Config.theme.font
                            font.pixelSize: 15
                            font.weight: Font.DemiBold
                            color: Colors.overBackground
                            Layout.fillWidth: true
                            elide: Text.ElideRight
                        }

                        StyledRect {
                            Layout.preferredWidth: 28
                            Layout.preferredHeight: 28
                            radius: Styling.radius(-4)
                            variant: mCloseMouse.containsMouse ? "error" : "transparent"

                            Text {
                                anchors.centerIn: parent
                                text: "✕"
                                font.pixelSize: 13
                                color: Colors.overSurfaceVariant
                            }

                            MouseArea {
                                id: mCloseMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: bluetoothWindow.selectedInfoDevice = null
                            }
                        }
                    }

                    Rectangle {
                        Layout.fillWidth: true
                        height: 1
                        color: Colors.outlineVariant
                        opacity: 0.3
                    }

                    // Info Rows
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        rowSpacing: 8
                        columnSpacing: 16

                        Text { text: "Address (MAC)"; color: Colors.overSurfaceVariant; font.pixelSize: 12 }
                        Text { text: bluetoothWindow.selectedInfoDevice?.address || ""; font.family: "monospace"; color: Colors.overBackground; font.pixelSize: 12 }

                        Text { text: "Address Type"; color: Colors.overSurfaceVariant; font.pixelSize: 12 }
                        Text { text: bluetoothWindow.selectedInfoDevice?.addressType || "public"; font.family: "monospace"; color: Colors.overBackground; font.pixelSize: 12 }

                        Text { text: "Device Class"; color: Colors.overSurfaceVariant; font.pixelSize: 12 }
                        Text { text: bluetoothWindow.selectedInfoDevice?.devClass || "Unknown"; font.family: "monospace"; color: Colors.overBackground; font.pixelSize: 12 }

                        Text { text: "Signal (RSSI)"; color: Colors.overSurfaceVariant; font.pixelSize: 12 }
                        Text { text: bluetoothWindow.selectedInfoDevice?.rssi || "N/A"; font.family: "monospace"; color: Colors.overBackground; font.pixelSize: 12 }

                        Text { text: "Modalias"; color: Colors.overSurfaceVariant; font.pixelSize: 12 }
                        Text { text: bluetoothWindow.selectedInfoDevice?.modalias || "N/A"; font.family: "monospace"; color: Colors.overBackground; font.pixelSize: 12; elide: Text.ElideRight; Layout.maximumWidth: 280 }

                        Text { text: "Paired / Bonded"; color: Colors.overSurfaceVariant; font.pixelSize: 12 }
                        Text { text: bluetoothWindow.selectedInfoDevice?.paired ? "Yes" : "No"; color: bluetoothWindow.selectedInfoDevice?.paired ? Colors.green : Colors.overBackground; font.pixelSize: 12 }

                        Text { text: "Trusted"; color: Colors.overSurfaceVariant; font.pixelSize: 12 }
                        Text { text: bluetoothWindow.selectedInfoDevice?.trusted ? "Yes" : "No"; color: bluetoothWindow.selectedInfoDevice?.trusted ? Colors.green : Colors.overBackground; font.pixelSize: 12 }

                        Text { text: "Blocked"; color: Colors.overSurfaceVariant; font.pixelSize: 12 }
                        Text { text: bluetoothWindow.selectedInfoDevice?.blocked ? "Yes" : "No"; color: bluetoothWindow.selectedInfoDevice?.blocked ? Colors.error : Colors.overBackground; font.pixelSize: 12 }
                    }

                    // UUIDs area
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 4

                        Text { text: "Advertised SDP UUIDs:"; color: Colors.overSurfaceVariant; font.pixelSize: 12 }

                        StyledRect {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 70
                            variant: "common"
                            radius: 6

                            Flickable {
                                anchors.fill: parent
                                anchors.margins: 6
                                contentWidth: parent.width - 12
                                contentHeight: uuidText.implicitHeight
                                clip: true

                                Text {
                                    id: uuidText
                                    width: parent.width
                                    text: bluetoothWindow.selectedInfoDevice?.uuidsString || "None reported"
                                    font.family: "monospace"
                                    font.pixelSize: 11
                                    color: Colors.overSurfaceVariant
                                    wrapMode: Text.WrapAnywhere
                                }
                            }
                        }
                    }

                    // Modal Buttons
                    RowLayout {
                        Layout.fillWidth: true
                        Layout.topMargin: 6
                        spacing: 8

                        StyledRect {
                            Layout.preferredHeight: 32
                            Layout.preferredWidth: cpText.implicitWidth + 24
                            radius: Styling.radius(-4)
                            variant: cpMouse.containsMouse ? "focus" : "common"

                            Text {
                                id: cpText
                                anchors.centerIn: parent
                                text: "📋 Copy MAC"
                                font.family: Config.theme.font
                                font.pixelSize: 12
                                color: Colors.overBackground
                            }

                            MouseArea {
                                id: cpMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (bluetoothWindow.selectedInfoDevice) {
                                        Quickshell.execDetached(["wl-copy", bluetoothWindow.selectedInfoDevice.address]);
                                    }
                                }
                            }
                        }

                        Item { Layout.fillWidth: true }

                        StyledRect {
                            Layout.preferredHeight: 32
                            Layout.preferredWidth: 80
                            radius: Styling.radius(-4)
                            variant: "primary"

                            Text {
                                anchors.centerIn: parent
                                text: "Close"
                                font.family: Config.theme.font
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                color: Styling.srItem("primary")
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: bluetoothWindow.selectedInfoDevice = null
                            }
                        }
                    }
                }
            }
        }

        // ==================== 6. INLINE RENAME DIALOG ====================
        Item {
            anchors.fill: parent
            visible: bluetoothWindow.renamingDevice !== null
            z: 99

            Rectangle {
                anchors.fill: parent
                color: Qt.rgba(0, 0, 0, 0.72)

                MouseArea {
                    anchors.fill: parent
                    onClicked: bluetoothWindow.renamingDevice = null
                }
            }

            StyledRect {
                anchors.centerIn: parent
                width: 380
                implicitHeight: renameCol.implicitHeight + 28
                radius: Styling.radius(-2)
                variant: "bg"
                enableBorder: true

                ColumnLayout {
                    id: renameCol
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    anchors.margins: 18
                    spacing: 12

                    Text {
                        text: "Rename Device Alias"
                        font.family: Config.theme.font
                        font.pixelSize: 15
                        font.weight: Font.DemiBold
                        color: Colors.overBackground
                    }

                    StyledRect {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        variant: "common"
                        radius: Styling.radius(-4)

                        TextInput {
                            id: renameField
                            anchors.fill: parent
                            anchors.margins: 8
                            text: bluetoothWindow.renameInputText
                            onTextChanged: bluetoothWindow.renameInputText = text
                            font.family: Config.theme.font
                            font.pixelSize: 13
                            color: Colors.overBackground
                            clip: true
                            onAccepted: {
                                if (bluetoothWindow.renamingDevice) {
                                    bluetoothWindow.renamingDevice.setAlias(bluetoothWindow.renameInputText);
                                    bluetoothWindow.renamingDevice = null;
                                }
                            }
                        }
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8

                        Item { Layout.fillWidth: true }

                        StyledRect {
                            Layout.preferredHeight: 32
                            Layout.preferredWidth: 70
                            radius: Styling.radius(-4)
                            variant: "common"

                            Text {
                                anchors.centerIn: parent
                                text: "Cancel"
                                font.family: Config.theme.font
                                font.pixelSize: 12
                                color: Colors.overBackground
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: bluetoothWindow.renamingDevice = null
                            }
                        }

                        StyledRect {
                            Layout.preferredHeight: 32
                            Layout.preferredWidth: 70
                            radius: Styling.radius(-4)
                            variant: "primary"

                            Text {
                                anchors.centerIn: parent
                                text: "Save"
                                font.family: Config.theme.font
                                font.pixelSize: 12
                                font.weight: Font.DemiBold
                                color: Styling.srItem("primary")
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (bluetoothWindow.renamingDevice) {
                                        bluetoothWindow.renamingDevice.setAlias(bluetoothWindow.renameInputText);
                                        bluetoothWindow.renamingDevice = null;
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
