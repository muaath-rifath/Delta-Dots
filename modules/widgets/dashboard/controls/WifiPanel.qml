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

Item {
    id: root

    property int maxContentWidth: 880
    readonly property int contentWidth: Math.min(width, maxContentWidth)
    readonly property real sideMargin: (width - contentWidth) / 2

    property string searchText: ""
    property string activeFilter: "all" // "all", "connected", "saved", "5ghz"
    property string openedSsid: ""
    property var selectedInfoAp: null
    property var passwordAp: null
    property string passwordText: ""
    property bool showPassword: false
    property bool showHiddenDialog: false
    property string hiddenSsidText: ""
    property string hiddenPasswordText: ""
    property bool hideWeak: false
    property string sortBy: "strength" // "strength", "name", "frequency"

    Component.onCompleted: {
        NetworkService.update();
        if (NetworkService.wifiEnabled) {
            NetworkService.rescanWifi();
        }
    }

    onVisibleChanged: {
        if (visible) {
            selectedInfoAp = null;
            passwordAp = null;
            showHiddenDialog = false;
            NetworkService.update();
            if (NetworkService.wifiEnabled) {
                NetworkService.rescanWifi();
            }
            if (openedSsid === "" && NetworkService.active) {
                openedSsid = NetworkService.active.ssid;
            }
        }
    }

    Connections {
        target: NetworkService
        function onActiveChanged() {
            if (root.openedSsid === "" && NetworkService.active) {
                root.openedSsid = NetworkService.active.ssid;
            }
        }
        function onFriendlyWifiNetworksChanged() {
            const nets = NetworkService.friendlyWifiNetworks || [];
            if (root.selectedInfoAp && !nets.find(n => n.ssid === root.selectedInfoAp.ssid)) {
                root.selectedInfoAp = null;
            }
            if (root.passwordAp && !nets.find(n => n.ssid === root.passwordAp.ssid)) {
                root.passwordAp = null;
            }
        }
    }

    Shortcut {
        sequence: "Escape"
        enabled: root.visible && (root.selectedInfoAp !== null || root.passwordAp !== null || root.showHiddenDialog)
        onActivated: {
            if (root.selectedInfoAp) {
                root.selectedInfoAp = null;
            } else if (root.passwordAp) {
                root.passwordAp = null;
            } else if (root.showHiddenDialog) {
                root.showHiddenDialog = false;
            }
        }
    }

    // Main layout container centered according to maxContentWidth
    Item {
        id: panelContainer
        width: root.contentWidth
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.top
        anchors.bottom: parent.bottom

        ColumnLayout {
            anchors.fill: parent
            spacing: 8

            // ==================== 1. HEADER ROW ====================
            StyledRect {
                Layout.fillWidth: true
                Layout.preferredHeight: 54
                variant: "internalbg"
                radius: Styling.radius(0)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 8

                    // Wi-Fi icon badge
                    StyledRect {
                        Layout.preferredWidth: 38
                        Layout.preferredHeight: 38
                        Layout.alignment: Qt.AlignVCenter
                        variant: NetworkService.wifiEnabled ? "primary" : "surface"
                        radius: Styling.radius(0)

                        Text {
                            anchors.centerIn: parent
                            text: {
                                if (!NetworkService.wifiEnabled) return Icons.wifiOff;
                                if (NetworkService.active) return Icons.wifiHigh;
                                return Icons.wifiMedium;
                            }
                            font.family: Icons.font
                            font.pixelSize: 18
                            color: NetworkService.wifiEnabled ? Styling.srItem("primary") : Colors.overSurfaceVariant
                        }
                    }

                    // Title & Subtitle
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
                                text: "Wi-Fi"
                                font.family: Config.theme.font
                                font.pixelSize: 15
                                font.weight: Font.DemiBold
                                color: Colors.overBackground
                            }

                            Text {
                                id: headerSubtitleText
                                text: {
                                    if (!NetworkService.wifiEnabled) return "Turned off";
                                    if (NetworkService.wifiStatus === "connecting") return "Connecting...";
                                    const total = NetworkService.friendlyWifiNetworks.length;
                                    if (NetworkService.active) {
                                        return `Connected: ${NetworkService.active.ssid} • ${total} networks nearby`;
                                    }
                                    return `Disconnected • ${total} networks available`;
                                }
                                font.family: Config.theme.font
                                font.pixelSize: 12
                                color: Colors.overSurfaceVariant
                            }
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Master Wi-Fi Power Pill Toggle
                    Item {
                        Layout.preferredWidth: 44
                        Layout.preferredHeight: 24
                        Layout.alignment: Qt.AlignVCenter

                        Switch {
                            id: powerSwitch
                            anchors.fill: parent
                            padding: 0
                            checked: NetworkService.wifiEnabled
                            onCheckedChanged: {
                                if (checked !== NetworkService.wifiEnabled) {
                                    NetworkService.enableWifi(checked);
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
                                tooltipText: powerSwitch.checked ? "Wi-Fi: ON" : "Wi-Fi: OFF"
                            }
                        }
                    }
                }
            }

            // ==================== 2. ADAPTER / INTERFACE STRIP ====================
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: NetworkService.wifiEnabled ? 40 : 0
                visible: NetworkService.wifiEnabled
                color: Qt.rgba(Colors.surface.r, Colors.surface.g, Colors.surface.b, 0.6)
                border.color: Qt.rgba(255, 255, 255, 0.04)
                border.width: 1
                radius: Styling.radius(0)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 16
                    spacing: 8

                    Text {
                        text: "📡"
                        font.pixelSize: 13
                        Layout.alignment: Qt.AlignVCenter
                    }

                    Text {
                        text: "Interface: "
                        font.family: Config.theme.font
                        font.pixelSize: 12
                        color: Colors.overSurfaceVariant
                        Layout.alignment: Qt.AlignVCenter
                    }

                    Text {
                        text: NetworkService.interfaceName || "wlan0"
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
                            text: NetworkService.ipAddress ? `IPv4: ${NetworkService.ipAddress}` : (NetworkService.active ? `BSSID: ${NetworkService.active.bssid}` : "Not Connected")
                            font.family: Config.theme.monoFont || "monospace"
                            font.pixelSize: 11
                            color: Colors.overSurfaceVariant
                            opacity: 0.8
                        }
                    }

                    Item { Layout.fillWidth: true }

                    // Captive Portal Button (if limited connectivity)
                    StyledRect {
                        visible: NetworkService.wifiStatus === "limited"
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: cpContent.implicitWidth + 20
                        Layout.alignment: Qt.AlignVCenter
                        variant: cpMouse.containsMouse ? "focus" : "common"
                        radius: Styling.radius(-4)

                        RowLayout {
                            id: cpContent
                            anchors.centerIn: parent
                            spacing: 5

                            Text {
                                text: Icons.globe
                                font.family: Icons.font
                                font.pixelSize: 12
                                color: Colors.warning
                            }

                            Text {
                                text: "Login Portal"
                                font.family: Config.theme.font
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: Colors.overBackground
                            }
                        }

                        MouseArea {
                            id: cpMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: NetworkService.openPublicWifiPortal()
                        }
                    }

                    // Connect to Hidden Network Button
                    StyledRect {
                        Layout.preferredHeight: 28
                        Layout.preferredWidth: hiddenContent.implicitWidth + 20
                        Layout.alignment: Qt.AlignVCenter
                        variant: hiddenMouse.containsMouse ? "focus" : "common"
                        radius: Styling.radius(-4)

                        RowLayout {
                            id: hiddenContent
                            anchors.centerIn: parent
                            spacing: 5

                            Text {
                                text: "+ Hidden..."
                                font.family: Config.theme.font
                                font.pixelSize: 11
                                font.weight: Font.Medium
                                color: hiddenMouse.containsMouse ? Colors.overBackground : Colors.overSurfaceVariant
                            }
                        }

                        MouseArea {
                            id: hiddenMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.hiddenSsidText = "";
                                root.hiddenPasswordText = "";
                                root.showHiddenDialog = true;
                            }
                        }

                        StyledToolTip {
                            visible: hiddenMouse.containsMouse
                            tooltipText: "Connect to a hidden or non-broadcasting Wi-Fi network"
                        }
                    }
                }
            }

            // ==================== 3. TOOLBAR ROW ====================
            RowLayout {
                Layout.fillWidth: true
                Layout.preferredHeight: NetworkService.wifiEnabled ? 48 : 0
                spacing: 8
                visible: NetworkService.wifiEnabled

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
                            text: root.searchText
                            onTextChanged: root.searchText = text
                            font.family: Config.theme.font
                            font.pixelSize: 13
                            color: Colors.overBackground
                            clip: true

                            Text {
                                text: "Search networks by SSID, BSSID, or security..."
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
                                    root.searchText = "";
                                }
                            }
                        }
                    }
                }

                // Filter Buttons Group
                RowLayout {
                    id: filterButtonsRow
                    Layout.preferredHeight: 36
                    spacing: 4

                    readonly property real defaultRadius: Styling.radius(0)
                    readonly property real selectedRadius: Styling.radius(0) / 2

                    // [ All ]
                    StyledRect {
                        id: btnFilterAll
                        Layout.preferredWidth: 48
                        Layout.preferredHeight: 36
                        readonly property bool isSelected: root.activeFilter === "all"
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
                            onClicked: root.activeFilter = "all"
                        }
                    }

                    // [ Connected ]
                    StyledRect {
                        id: btnFilterConnected
                        Layout.preferredWidth: 84
                        Layout.preferredHeight: 36
                        readonly property bool isSelected: root.activeFilter === "connected"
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
                            onClicked: root.activeFilter = "connected"
                        }
                    }

                    // [ Saved ]
                    StyledRect {
                        id: btnFilterSaved
                        Layout.preferredWidth: 62
                        Layout.preferredHeight: 36
                        readonly property bool isSelected: root.activeFilter === "saved"
                        variant: isSelected ? "primary" : (mouseFilterSaved.containsMouse ? "focus" : "common")

                        topLeftRadius: isSelected ? filterButtonsRow.selectedRadius : filterButtonsRow.defaultRadius
                        bottomLeftRadius: isSelected ? filterButtonsRow.selectedRadius : filterButtonsRow.defaultRadius
                        topRightRadius: isSelected ? filterButtonsRow.selectedRadius : filterButtonsRow.defaultRadius
                        bottomRightRadius: isSelected ? filterButtonsRow.selectedRadius : filterButtonsRow.defaultRadius

                        scale: mouseFilterSaved.pressed ? 0.96 : 1.0
                        Behavior on scale { enabled: Config.animDuration > 0; NumberAnimation { duration: 100 } }

                        Text {
                            anchors.centerIn: parent
                            text: "Saved"
                            font.family: Config.theme.font
                            font.pixelSize: 12
                            font.weight: btnFilterSaved.isSelected ? Font.DemiBold : Font.Normal
                            color: btnFilterSaved.isSelected ? Styling.srItem("primary") : (mouseFilterSaved.containsMouse ? Colors.overBackground : Colors.overSurfaceVariant)
                        }

                        MouseArea {
                            id: mouseFilterSaved
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.activeFilter = "saved"
                        }
                    }

                    // [ 5 GHz ]
                    StyledRect {
                        id: btnFilter5G
                        Layout.preferredWidth: 54
                        Layout.preferredHeight: 36
                        readonly property bool isSelected: root.activeFilter === "5ghz"
                        variant: isSelected ? "primary" : (mouseFilter5G.containsMouse ? "focus" : "common")

                        topLeftRadius: isSelected ? filterButtonsRow.selectedRadius : filterButtonsRow.defaultRadius
                        bottomLeftRadius: isSelected ? filterButtonsRow.selectedRadius : filterButtonsRow.defaultRadius
                        topRightRadius: filterButtonsRow.defaultRadius
                        bottomRightRadius: filterButtonsRow.defaultRadius

                        scale: mouseFilter5G.pressed ? 0.96 : 1.0
                        Behavior on scale { enabled: Config.animDuration > 0; NumberAnimation { duration: 100 } }

                        Text {
                            anchors.centerIn: parent
                            text: "5 GHz"
                            font.family: Config.theme.font
                            font.pixelSize: 12
                            font.weight: btnFilter5G.isSelected ? Font.DemiBold : Font.Normal
                            color: btnFilter5G.isSelected ? Styling.srItem("primary") : (mouseFilter5G.containsMouse ? Colors.overBackground : Colors.overSurfaceVariant)
                        }

                        MouseArea {
                            id: mouseFilter5G
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.activeFilter = "5ghz"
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

                            // Hide Weak Networks item
                            StyledRect {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 30
                                radius: Styling.radius(-4)
                                variant: weakMouse.containsMouse ? "primary" : "transparent"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    Text {
                                        text: root.hideWeak ? "✓" : " "
                                        font.family: Config.theme.font
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                        color: weakMouse.containsMouse ? Styling.srItem("primary") : Colors.primary
                                        Layout.preferredWidth: 14
                                    }

                                    Text {
                                        text: "Hide Weak (< 25%)"
                                        font.family: Config.theme.font
                                        font.pixelSize: 12
                                        color: weakMouse.containsMouse ? Styling.srItem("primary") : Colors.overBackground
                                        Layout.fillWidth: true
                                    }
                                }

                                MouseArea {
                                    id: weakMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: root.hideWeak = !root.hideWeak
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

                            // Sort: Signal Strength
                            StyledRect {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 30
                                radius: Styling.radius(-4)
                                variant: sortStrMouse.containsMouse ? "primary" : "transparent"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    Text {
                                        text: root.sortBy === "strength" ? "✓" : " "
                                        font.family: Config.theme.font
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                        color: sortStrMouse.containsMouse ? Styling.srItem("primary") : Colors.primary
                                        Layout.preferredWidth: 14
                                    }

                                    Text {
                                        text: "Sort: Signal Strength"
                                        font.family: Config.theme.font
                                        font.pixelSize: 12
                                        color: sortStrMouse.containsMouse ? Styling.srItem("primary") : Colors.overBackground
                                        Layout.fillWidth: true
                                    }
                                }

                                MouseArea {
                                    id: sortStrMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.sortBy = "strength";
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
                                        text: root.sortBy === "name" ? "✓" : " "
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
                                        root.sortBy = "name";
                                        optionsPopup.close();
                                    }
                                }
                            }

                            // Sort: Frequency / Band
                            StyledRect {
                                Layout.fillWidth: true
                                Layout.preferredHeight: 30
                                radius: Styling.radius(-4)
                                variant: sortFreqMouse.containsMouse ? "primary" : "transparent"

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 8
                                    anchors.rightMargin: 8
                                    spacing: 8

                                    Text {
                                        text: root.sortBy === "frequency" ? "✓" : " "
                                        font.family: Config.theme.font
                                        font.pixelSize: 12
                                        font.weight: Font.Bold
                                        color: sortFreqMouse.containsMouse ? Styling.srItem("primary") : Colors.primary
                                        Layout.preferredWidth: 14
                                    }

                                    Text {
                                        text: "Sort: Band (5 GHz first)"
                                        font.family: Config.theme.font
                                        font.pixelSize: 12
                                        color: sortFreqMouse.containsMouse ? Styling.srItem("primary") : Colors.overBackground
                                        Layout.fillWidth: true
                                    }
                                }

                                MouseArea {
                                    id: sortFreqMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        root.sortBy = "frequency";
                                        optionsPopup.close();
                                    }
                                }
                            }
                        }
                    }
                }

                // Rescan Button 🔄
                StyledRect {
                    id: btnScanRect
                    Layout.preferredWidth: 36
                    Layout.preferredHeight: 36
                    Layout.alignment: Qt.AlignVCenter
                    variant: NetworkService.wifiScanning ? "primary" : (mouseScan.containsMouse ? "focus" : "common")
                    radius: Styling.radius(0)

                    scale: mouseScan.pressed ? 0.95 : 1.0
                    Behavior on scale { enabled: Config.animDuration > 0; NumberAnimation { duration: 100 } }

                    Text {
                        id: scanIconText
                        anchors.centerIn: parent
                        text: Icons.sync || "🔄"
                        font.family: Icons.font
                        font.pixelSize: 16
                        color: NetworkService.wifiScanning ? Styling.srItem("primary") : (mouseScan.containsMouse ? Colors.overBackground : Colors.overSurfaceVariant)

                        RotationAnimation on rotation {
                            running: NetworkService.wifiScanning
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
                        onClicked: NetworkService.rescanWifi()
                    }

                    StyledToolTip {
                        visible: mouseScan.containsMouse
                        tooltipText: NetworkService.wifiScanning ? "Scanning for networks..." : "Scan for Wi-Fi networks"
                    }
                }
            }

            // ==================== 4. NETWORK LIST ====================
            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true
                clip: true

                ListView {
                    id: networkListView
                    anchors.fill: parent
                    anchors.topMargin: 4
                    anchors.bottomMargin: 8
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

                        background: Rectangle { color: "transparent" }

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
                        if (!NetworkService.wifiEnabled) return [];
                        let raw = NetworkService.friendlyWifiNetworks || [];
                        const q = root.searchText.trim().toLowerCase();
                        const filter = root.activeFilter;

                        let filtered = raw.filter(ap => {
                            if (!ap || !ap.ssid) return false;
                            if (root.hideWeak && ap.strength < 25 && !ap.active) return false;
                            if (filter === "connected" && !ap.active) return false;
                            if (filter === "saved" && !ap.isSaved) return false;
                            if (filter === "5ghz" && !ap.is5GHz) return false;

                            if (q !== "") {
                                const ssid = (ap.ssid || "").toLowerCase();
                                const bssid = (ap.bssid || "").toLowerCase();
                                const sec = (ap.security || "").toLowerCase();
                                if (ssid.indexOf(q) === -1 && bssid.indexOf(q) === -1 && sec.indexOf(q) === -1) {
                                    return false;
                                }
                            }
                            return true;
                        });

                        if (root.sortBy === "name") {
                            filtered.sort((a, b) => (a.ssid || "").localeCompare(b.ssid || ""));
                        } else if (root.sortBy === "frequency") {
                            filtered.sort((a, b) => b.frequency - a.frequency);
                        } else {
                            filtered.sort((a, b) => {
                                if (a.active && !b.active) return -1;
                                if (!a.active && b.active) return 1;
                                return b.strength - a.strength;
                            });
                        }

                        return filtered;
                    }

                    delegate: Item {
                        id: cardDelegate
                        required property var modelData
                        required property int index

                        readonly property bool isOpen: root.openedSsid === modelData.ssid
                        readonly property bool isConnected: modelData.active
                        readonly property bool isConnecting: NetworkService.wifiConnectTarget === modelData || (isConnected && NetworkService.wifiStatus === "connecting")

                        readonly property var apActions: {
                            const list = [];
                            if (cardDelegate.modelData.isSecure) {
                                list.push({
                                    id: "password",
                                    text: "Password / Key",
                                    icon: Icons.lock,
                                    enabled: true,
                                    tooltip: "Enter or update security key",
                                    action: function() {
                                        root.passwordAp = cardDelegate.modelData;
                                        root.passwordText = "";
                                        root.showPassword = false;
                                    }
                                });
                            }
                            list.push({
                                id: "info",
                                text: "Show Info",
                                icon: Icons.info,
                                enabled: true,
                                tooltip: "View technical connection parameters and IP configuration",
                                action: function() {
                                    root.selectedInfoAp = cardDelegate.modelData;
                                }
                            });
                            if (cardDelegate.isConnected && NetworkService.wifiStatus === "limited") {
                                list.push({
                                    id: "portal",
                                    text: "Captive Portal",
                                    icon: Icons.globe,
                                    enabled: true,
                                    tooltip: "Open captive login browser portal",
                                    action: function() {
                                        NetworkService.openPublicWifiPortal();
                                    }
                                });
                            }
                            return list;
                        }

                        width: networkListView.width - (ambxstScrollBar.visible ? 10 : 0)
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

                                // Top Row
                                RowLayout {
                                    Layout.fillWidth: true
                                    Layout.preferredHeight: 56
                                    spacing: 12

                                    // Signal Avatar
                                    StyledRect {
                                        Layout.preferredWidth: 40
                                        Layout.preferredHeight: 40
                                        Layout.alignment: Qt.AlignVCenter
                                        radius: Styling.radius(-2)
                                        variant: cardDelegate.isConnected ? "primary" : "surface"

                                        Text {
                                            anchors.centerIn: parent
                                            text: {
                                                const s = cardDelegate.modelData?.strength ?? 0;
                                                if (s > 80) return Icons.wifiHigh;
                                                if (s > 55) return Icons.wifiMedium;
                                                if (s > 30) return Icons.wifiLow;
                                                if (s > 0) return Icons.wifiNone;
                                                return Icons.wifiOff;
                                            }
                                            font.family: Icons.font
                                            font.pixelSize: 18
                                            color: cardDelegate.isConnected ? Styling.srItem("primary") : Colors.overSurfaceVariant
                                        }

                                        // Lock indicator in corner
                                        Text {
                                            anchors.right: parent.right
                                            anchors.bottom: parent.bottom
                                            anchors.margins: 4
                                            visible: cardDelegate.modelData?.isSecure ?? false
                                            text: Icons.lock
                                            font.family: Icons.font
                                            font.pixelSize: 9
                                            color: cardDelegate.isConnected ? Styling.srItem("primary") : Colors.overSurfaceVariant
                                        }
                                    }

                                    // Network Information
                                    ColumnLayout {
                                        Layout.alignment: Qt.AlignVCenter
                                        spacing: 3

                                        RowLayout {
                                            spacing: 6

                                            Text {
                                                text: cardDelegate.modelData.ssid
                                                font.family: Config.theme.font
                                                font.pixelSize: 13
                                                font.weight: Font.Medium
                                                color: Colors.overBackground
                                                elide: Text.ElideRight
                                                Layout.maximumWidth: 260
                                            }

                                            Text {
                                                visible: cardDelegate.modelData.isSecure
                                                text: Icons.lock
                                                font.family: Icons.font
                                                font.pixelSize: 12
                                                color: Colors.overSurfaceVariant
                                                opacity: 0.8
                                            }

                                            StyledRect {
                                                visible: cardDelegate.modelData.is5GHz
                                                Layout.preferredHeight: 18
                                                Layout.preferredWidth: b5gText.implicitWidth + 8
                                                variant: "focus"
                                                radius: 4

                                                Text {
                                                    id: b5gText
                                                    anchors.centerIn: parent
                                                    text: "5G"
                                                    font.family: Config.theme.monoFont || "monospace"
                                                    font.pixelSize: 10
                                                    font.weight: Font.Bold
                                                    color: Colors.overSurfaceVariant
                                                }
                                            }

                                            StyledRect {
                                                visible: cardDelegate.modelData.isSaved && !cardDelegate.isConnected
                                                Layout.preferredHeight: 18
                                                Layout.preferredWidth: savedLabel.implicitWidth + 8
                                                variant: "common"
                                                radius: 4

                                                Text {
                                                    id: savedLabel
                                                    anchors.centerIn: parent
                                                    text: "Saved"
                                                    font.family: Config.theme.font
                                                    font.pixelSize: 10
                                                    color: Colors.overSurfaceVariant
                                                }
                                            }
                                        }

                                        // Subtitle row
                                        RowLayout {
                                            spacing: 6

                                            Text {
                                                text: cardDelegate.isConnected ? "Connected" : (cardDelegate.modelData.isSaved ? "Saved" : "Available")
                                                font.family: Config.theme.font
                                                font.pixelSize: 12
                                                font.weight: cardDelegate.isConnected ? Font.Medium : Font.Normal
                                                color: cardDelegate.isConnected ? Colors.green : Colors.overSurfaceVariant
                                            }

                                            Text {
                                                text: "•"
                                                font.pixelSize: 10
                                                color: Colors.overSurfaceVariant
                                                opacity: 0.5
                                            }

                                            Text {
                                                text: `${cardDelegate.modelData.strength}%`
                                                font.family: Config.theme.font
                                                font.pixelSize: 11
                                                color: Colors.overSurfaceVariant
                                            }

                                            Text {
                                                text: "•"
                                                font.pixelSize: 10
                                                color: Colors.overSurfaceVariant
                                                opacity: 0.5
                                            }

                                            Text {
                                                text: cardDelegate.modelData.security || "Open"
                                                font.family: Config.theme.font
                                                font.pixelSize: 11
                                                color: Colors.overSurfaceVariant
                                                opacity: 0.8
                                            }

                                            Text {
                                                text: "•"
                                                font.pixelSize: 10
                                                color: Colors.overSurfaceVariant
                                                opacity: 0.5
                                            }

                                            Text {
                                                text: cardDelegate.modelData.bssid
                                                font.family: Config.theme.monoFont || "monospace"
                                                font.pixelSize: 11
                                                color: Colors.overSurfaceVariant
                                                opacity: 0.7
                                            }
                                        }
                                    }

                                    Item { Layout.fillWidth: true }

                                    // Action buttons (Connect / Disconnect + Expand Caret)
                                    RowLayout {
                                        Layout.alignment: Qt.AlignRight | Qt.AlignVCenter
                                        spacing: 8

                                        StyledRect {
                                            id: btnActionRect
                                            Layout.preferredHeight: 32
                                            Layout.preferredWidth: 88
                                            radius: Styling.radius(-2)
                                            variant: cardDelegate.isConnecting
                                                ? "focus"
                                                : (cardDelegate.isConnected
                                                    ? (actionMouse.containsMouse ? "error" : "common")
                                                    : (actionMouse.containsMouse ? "primaryfocus" : "primary"))

                                            scale: (actionMouse.pressed && !cardDelegate.isConnecting) ? 0.96 : 1.0
                                            Behavior on scale { enabled: Config.animDuration > 0; NumberAnimation { duration: 100 } }

                                            Text {
                                                anchors.centerIn: parent
                                                text: cardDelegate.isConnecting ? "Connecting..." : (cardDelegate.isConnected ? "Disconnect" : "Connect")
                                                font.family: Config.theme.font
                                                font.pixelSize: 12
                                                font.weight: cardDelegate.isConnected ? Font.Normal : Font.DemiBold
                                                color: cardDelegate.isConnecting
                                                    ? Colors.overSurfaceVariant
                                                    : (cardDelegate.isConnected
                                                        ? (actionMouse.containsMouse ? Styling.srItem("error") : Colors.overBackground)
                                                        : Styling.srItem("primary"))
                                            }

                                            MouseArea {
                                                id: actionMouse
                                                anchors.fill: parent
                                                hoverEnabled: !cardDelegate.isConnecting
                                                cursorShape: cardDelegate.isConnecting ? Qt.ArrowCursor : Qt.PointingHandCursor
                                                enabled: !cardDelegate.isConnecting
                                                onClicked: {
                                                    if (cardDelegate.isConnected) {
                                                        NetworkService.disconnectWifiNetwork();
                                                    } else {
                                                        if (cardDelegate.modelData.isSecure && !cardDelegate.modelData.isSaved) {
                                                            root.passwordAp = cardDelegate.modelData;
                                                            root.passwordText = "";
                                                            root.showPassword = false;
                                                        } else {
                                                            NetworkService.connectToWifiNetwork(cardDelegate.modelData);
                                                        }
                                                    }
                                                }
                                            }
                                        }

                                        // Caret expand button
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
                                                        root.openedSsid = "";
                                                    } else {
                                                        root.openedSsid = cardDelegate.modelData.ssid;
                                                    }
                                                }
                                            }
                                        }
                                    }
                                }

                                // Card Drawer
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

                                        // Technical Meta strip
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 16

                                            Text {
                                                text: `BSSID: <strong>${cardDelegate.modelData.bssid}</strong>`
                                                textFormat: Text.RichText
                                                font.family: Config.theme.font
                                                font.pixelSize: 11
                                                color: Colors.overSurfaceVariant
                                            }

                                            Text {
                                                text: `Frequency: <strong>${cardDelegate.modelData.frequency} MHz (Ch ${cardDelegate.modelData.channel || "?"})</strong>`
                                                textFormat: Text.RichText
                                                font.family: Config.theme.font
                                                font.pixelSize: 11
                                                color: Colors.overSurfaceVariant
                                            }

                                            Text {
                                                text: `Security: <strong>${cardDelegate.modelData.security || "Open"}</strong>`
                                                textFormat: Text.RichText
                                                font.family: Config.theme.font
                                                font.pixelSize: 11
                                                color: Colors.overSurfaceVariant
                                            }
                                        }

                                        // Actions Strip with Elastic Sliding Highlight
                                        Item {
                                            id: actionsStrip
                                            Layout.fillWidth: true
                                            Layout.preferredHeight: 30

                                            property int hoveredIndex: -1
                                            property Item currentHoveredItem: (hoveredIndex >= 0 && hoveredIndex < actionsRepeater.count) ? actionsRepeater.itemAt(hoveredIndex) : null

                                            property real tx: currentHoveredItem ? currentHoveredItem.x : 0
                                            property real ty: currentHoveredItem ? currentHoveredItem.y : 0
                                            property real tw: currentHoveredItem ? currentHoveredItem.width : 0
                                            property real th: currentHoveredItem ? currentHoveredItem.height : 28

                                            property real t1x: tx
                                            property real t1w: tw

                                            Behavior on t1x {
                                                enabled: Config.animDuration > 0
                                                NumberAnimation { duration: Math.max(Config.animDuration / 3, 70); easing.type: Easing.OutSine }
                                            }
                                            Behavior on t1w {
                                                enabled: Config.animDuration > 0
                                                NumberAnimation { duration: Math.max(Config.animDuration / 3, 70); easing.type: Easing.OutSine }
                                            }

                                            property real t2x: tx
                                            property real t2w: tw

                                            Behavior on t2x {
                                                enabled: Config.animDuration > 0
                                                NumberAnimation { duration: Math.max(Config.animDuration, 180); easing.type: Easing.OutSine }
                                            }
                                            Behavior on t2w {
                                                enabled: Config.animDuration > 0
                                                NumberAnimation { duration: Math.max(Config.animDuration, 180); easing.type: Easing.OutSine }
                                            }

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

                                            Row {
                                                id: actionsRow
                                                anchors.left: parent.left
                                                anchors.verticalCenter: parent.verticalCenter
                                                spacing: 4
                                                z: 1

                                                Repeater {
                                                    id: actionsRepeater
                                                    model: cardDelegate.apActions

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
                                                            }

                                                            Text {
                                                                text: actionItem.modelData.text
                                                                font.family: Config.theme.font
                                                                font.pixelSize: 12
                                                                font.weight: actionItem.isHovered ? Font.Medium : Font.Normal
                                                                color: actionItem.isHovered ? Styling.srItem("primary") : Colors.overSurfaceVariant
                                                                Layout.alignment: Qt.AlignVCenter
                                                            }
                                                        }

                                                        scale: actionMouse.pressed && actionItem.isItemEnabled ? 0.95 : 1.0
                                                        Behavior on scale { enabled: Config.animDuration > 0; NumberAnimation { duration: 100 } }

                                                        MouseArea {
                                                            id: actionMouse
                                                            anchors.fill: parent
                                                            hoverEnabled: true
                                                            cursorShape: actionItem.isItemEnabled ? Qt.PointingHandCursor : Qt.ForbiddenCursor
                                                            onEntered: actionsStrip.hoveredIndex = actionItem.index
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
                                                            tooltipText: actionItem.modelData.tooltip || ""
                                                        }
                                                    }
                                                }
                                            }

                                            // Forget Network Button
                                            StyledRect {
                                                id: btnForgetRect
                                                visible: cardDelegate.modelData.isSaved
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
                                                        text: "Forget Network"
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
                                                    onClicked: NetworkService.forgetNetwork(cardDelegate.modelData.ssid)
                                                }

                                                StyledToolTip {
                                                    visible: forgetMouse.containsMouse
                                                    tooltipText: "Delete saved Wi-Fi profile and credentials"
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
                    visible: networkListView.count === 0
                    text: {
                        if (!NetworkService.wifiEnabled) return "Wi-Fi is turned off";
                        if (NetworkService.wifiScanning) return "Scanning for nearby networks...";
                        if (root.searchText !== "") return `No networks matching "${root.searchText}"`;
                        return "No networks found";
                    }
                    font.family: Config.theme.font
                    font.pixelSize: 14
                    color: Colors.overSurfaceVariant
                }
            }
        }
    }

    // ==================== 5. TECHNICAL DIAGNOSTIC INSPECTOR MODAL ====================
    Item {
        anchors.fill: parent
        visible: root.selectedInfoAp !== null
        z: 99

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.72)

            MouseArea {
                anchors.fill: parent
                onClicked: root.selectedInfoAp = null
            }
        }

        StyledRect {
            id: infoModalBox
            anchors.centerIn: parent
            width: Math.min(parent.width - 40, 480)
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
                        text: `${root.selectedInfoAp?.ssid || "Network"}: Connection Information`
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
                            onClicked: root.selectedInfoAp = null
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

                    Text { text: "SSID"; color: Colors.overSurfaceVariant; font.pixelSize: 12 }
                    Text { text: root.selectedInfoAp?.ssid || ""; font.family: "monospace"; color: Colors.overBackground; font.pixelSize: 12 }

                    Text { text: "Hardware Address (BSSID)"; color: Colors.overSurfaceVariant; font.pixelSize: 12 }
                    Text { text: root.selectedInfoAp?.bssid || ""; font.family: "monospace"; color: Colors.overBackground; font.pixelSize: 12 }

                    Text { text: "Interface"; color: Colors.overSurfaceVariant; font.pixelSize: 12 }
                    Text { text: NetworkService.interfaceName || "wlan0"; font.family: "monospace"; color: Colors.overBackground; font.pixelSize: 12 }

                    Text { text: "Signal Strength"; color: Colors.overSurfaceVariant; font.pixelSize: 12 }
                    Text { text: `${root.selectedInfoAp?.strength || 0}% (~${Math.round((root.selectedInfoAp?.strength || 0) / 2 - 100)} dBm)`; font.family: "monospace"; color: Colors.overBackground; font.pixelSize: 12 }

                    Text { text: "Frequency & Channel"; color: Colors.overSurfaceVariant; font.pixelSize: 12 }
                    Text { text: `${root.selectedInfoAp?.frequency || 0} MHz (Channel ${root.selectedInfoAp?.channel || "?"})`; font.family: "monospace"; color: Colors.overBackground; font.pixelSize: 12 }

                    Text { text: "Band"; color: Colors.overSurfaceVariant; font.pixelSize: 12 }
                    Text { text: root.selectedInfoAp?.bandString || "2.4 GHz"; font.family: "monospace"; color: Colors.overBackground; font.pixelSize: 12 }

                    Text { text: "Security Protocol"; color: Colors.overSurfaceVariant; font.pixelSize: 12 }
                    Text { text: root.selectedInfoAp?.security || "None (Open)"; font.family: "monospace"; color: Colors.overBackground; font.pixelSize: 12 }

                    Text { text: "State"; color: Colors.overSurfaceVariant; font.pixelSize: 12 }
                    Text { text: root.selectedInfoAp?.active ? "Connected" : (root.selectedInfoAp?.isSaved ? "Saved Profile" : "Available"); color: root.selectedInfoAp?.active ? Colors.green : Colors.overBackground; font.pixelSize: 12 }

                    Text { text: "IPv4 Address"; color: Colors.overSurfaceVariant; font.pixelSize: 12 }
                    Text { text: (root.selectedInfoAp?.active && NetworkService.ipAddress) ? NetworkService.ipAddress : "Not assigned"; font.family: "monospace"; color: Colors.overBackground; font.pixelSize: 12 }

                    Text { text: "Gateway / Router"; color: Colors.overSurfaceVariant; font.pixelSize: 12 }
                    Text { text: (root.selectedInfoAp?.active && NetworkService.gateway) ? NetworkService.gateway : "N/A"; font.family: "monospace"; color: Colors.overBackground; font.pixelSize: 12 }

                    Text { text: "DNS Server"; color: Colors.overSurfaceVariant; font.pixelSize: 12 }
                    Text { text: (root.selectedInfoAp?.active && NetworkService.dns) ? NetworkService.dns : "N/A"; font.family: "monospace"; color: Colors.overBackground; font.pixelSize: 12 }
                }

                // Modal Buttons
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 6
                    spacing: 8

                    StyledRect {
                        Layout.preferredHeight: 32
                        Layout.preferredWidth: cpBssidText.implicitWidth + 24
                        radius: Styling.radius(-4)
                        variant: cpBssidMouse.containsMouse ? "focus" : "common"

                        Text {
                            id: cpBssidText
                            anchors.centerIn: parent
                            text: "📋 Copy BSSID"
                            font.family: Config.theme.font
                            font.pixelSize: 12
                            color: Colors.overBackground
                        }

                        MouseArea {
                            id: cpBssidMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (root.selectedInfoAp) {
                                    Quickshell.execDetached(["wl-copy", root.selectedInfoAp.bssid]);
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
                            onClicked: root.selectedInfoAp = null
                        }
                    }
                }
            }
        }
    }

    // ==================== 6. PASSWORD PROMPT DIALOG ====================
    Item {
        anchors.fill: parent
        visible: root.passwordAp !== null
        z: 99

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.72)

            MouseArea {
                anchors.fill: parent
                onClicked: root.passwordAp = null
            }
        }

        StyledRect {
            anchors.centerIn: parent
            width: Math.min(parent.width - 40, 380)
            implicitHeight: passCol.implicitHeight + 28
            radius: Styling.radius(-2)
            variant: "bg"
            enableBorder: true

            ColumnLayout {
                id: passCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 18
                spacing: 12

                Text {
                    text: `Connect to "${root.passwordAp?.ssid || "Network"}"`
                    font.family: Config.theme.font
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                    color: Colors.overBackground
                }

                Text {
                    text: `Enter security password (${root.passwordAp?.security || "WPA/WPA2"})`
                    font.family: Config.theme.font
                    font.pixelSize: 12
                    color: Colors.overSurfaceVariant
                }

                StyledRect {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    variant: "common"
                    radius: Styling.radius(-4)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 8
                        anchors.rightMargin: 8
                        spacing: 6

                        TextInput {
                            id: passwordField
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            text: root.passwordText
                            onTextChanged: root.passwordText = text
                            echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                            font.family: Config.theme.font
                            font.pixelSize: 13
                            color: Colors.overBackground
                            clip: true
                            focus: root.passwordAp !== null
                            onAccepted: {
                                if (root.passwordAp) {
                                    NetworkService.connectWithPassword(root.passwordAp, root.passwordText);
                                    root.passwordAp = null;
                                }
                            }
                        }

                        Text {
                            text: root.showPassword ? "👁️" : "🔒"
                            font.pixelSize: 14
                            Layout.alignment: Qt.AlignVCenter
                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.showPassword = !root.showPassword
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
                            onClicked: root.passwordAp = null
                        }
                    }

                    StyledRect {
                        Layout.preferredHeight: 32
                        Layout.preferredWidth: 80
                        radius: Styling.radius(-4)
                        variant: "primary"

                        Text {
                            anchors.centerIn: parent
                            text: "Connect"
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
                                if (root.passwordAp) {
                                    NetworkService.connectWithPassword(root.passwordAp, root.passwordText);
                                    root.passwordAp = null;
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // ==================== 7. CONNECT TO HIDDEN NETWORK DIALOG ====================
    Item {
        anchors.fill: parent
        visible: root.showHiddenDialog
        z: 99

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.72)

            MouseArea {
                anchors.fill: parent
                onClicked: root.showHiddenDialog = false
            }
        }

        StyledRect {
            anchors.centerIn: parent
            width: Math.min(parent.width - 40, 380)
            implicitHeight: hiddenCol.implicitHeight + 28
            radius: Styling.radius(-2)
            variant: "bg"
            enableBorder: true

            ColumnLayout {
                id: hiddenCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 18
                spacing: 12

                Text {
                    text: "Connect to Hidden Wi-Fi Network"
                    font.family: Config.theme.font
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                    color: Colors.overBackground
                }

                Text {
                    text: "Network Name (SSID)"
                    font.family: Config.theme.font
                    font.pixelSize: 12
                    color: Colors.overSurfaceVariant
                }

                StyledRect {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    variant: "common"
                    radius: Styling.radius(-4)

                    TextInput {
                        anchors.fill: parent
                        anchors.margins: 8
                        text: root.hiddenSsidText
                        onTextChanged: root.hiddenSsidText = text
                        font.family: Config.theme.font
                        font.pixelSize: 13
                        color: Colors.overBackground
                        clip: true
                    }
                }

                Text {
                    text: "Password / Passphrase"
                    font.family: Config.theme.font
                    font.pixelSize: 12
                    color: Colors.overSurfaceVariant
                }

                StyledRect {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 38
                    variant: "common"
                    radius: Styling.radius(-4)

                    TextInput {
                        anchors.fill: parent
                        anchors.margins: 8
                        text: root.hiddenPasswordText
                        onTextChanged: root.hiddenPasswordText = text
                        echoMode: TextInput.Password
                        font.family: Config.theme.font
                        font.pixelSize: 13
                        color: Colors.overBackground
                        clip: true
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
                            onClicked: root.showHiddenDialog = false
                        }
                    }

                    StyledRect {
                        Layout.preferredHeight: 32
                        Layout.preferredWidth: 80
                        radius: Styling.radius(-4)
                        variant: "primary"
                        enabled: root.hiddenSsidText.trim() !== ""

                        Text {
                            anchors.centerIn: parent
                            text: "Connect"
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
                                if (root.hiddenSsidText.trim() !== "") {
                                    if (root.hiddenPasswordText !== "") {
                                        Quickshell.execDetached(["nmcli", "dev", "wifi", "connect", root.hiddenSsidText.trim(), "password", root.hiddenPasswordText, "hidden", "yes"]);
                                    } else {
                                        Quickshell.execDetached(["nmcli", "dev", "wifi", "connect", root.hiddenSsidText.trim(), "hidden", "yes"]);
                                    }
                                    root.showHiddenDialog = false;
                                    NetworkService.rescanWifi();
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
