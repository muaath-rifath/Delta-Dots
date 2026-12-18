import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import Qt5Compat.GraphicalEffects
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.modules.theme
import qs.modules.services
import qs.modules.components
import qs.config

MouseArea {
    id: root

    required property var bar
    required property SystemTrayItem item
    property int trayItemSize: 20
    property bool isHovered: false

    acceptedButtons: Qt.LeftButton | Qt.RightButton
    visible: !isBluetooth && !isWifi
    Layout.fillHeight: bar.orientation === "horizontal" && visible
    Layout.fillWidth: bar.orientation === "vertical" && visible
    implicitWidth: visible ? trayItemSize : 0
    implicitHeight: visible ? trayItemSize : 0
    Layout.preferredWidth: visible ? trayItemSize : 0
    Layout.preferredHeight: visible ? trayItemSize : 0

    readonly property bool isBluetooth: {
        const id = (root.item.id || "").toLowerCase();
        const title = (root.item.title || "").toLowerCase();
        return id.indexOf("blue") !== -1 || title.indexOf("blue") !== -1;
    }

    readonly property bool isWifi: {
        const id = (root.item.id || "").toLowerCase();
        const title = (root.item.title || "").toLowerCase();
        return id.indexOf("nm-applet") !== -1 || id.indexOf("network") !== -1 || id.indexOf("wifi") !== -1 ||
               title.indexOf("network") !== -1 || title.indexOf("wifi") !== -1;
    }

    readonly property bool isKdeConnect: {
        const id = (root.item.id || "").toLowerCase();
        const title = (root.item.title || "").toLowerCase();
        const icon = (root.item.icon || "").toString().toLowerCase();
        return id.indexOf("kdeconnect") !== -1 || id.indexOf("kde connect") !== -1 ||
               title.indexOf("kdeconnect") !== -1 || title.indexOf("kde connect") !== -1 ||
               icon.indexOf("kdeconnect") !== -1;
    }

    readonly property bool isCustomGlyph: isBluetooth || isWifi || isKdeConnect

    readonly property string bluetoothGlyph: {
        const iconStr = (root.item.icon || "").toString().toLowerCase();
        const isOff = iconStr.includes("disable") || iconStr.includes("off");
        if (!BluetoothService.enabled || isOff)
            return Icons.bluetoothOff;
        if (BluetoothService.connected || BluetoothService.connectedDevices > 0 || iconStr.includes("active"))
            return Icons.bluetoothConnected;
        return Icons.bluetooth;
    }

    readonly property string wifiGlyph: {
        if (NetworkService.ethernet)
            return Icons.ethernet;
        if (!NetworkService.wifiEnabled && NetworkService.wifiStatus === "disabled")
            return Icons.wifiOff;

        const strength = NetworkService.active ? NetworkService.active.signalQuality : NetworkService.networkStrength;
        if (strength > 0) {
            if (strength <= 25) return Icons.wifiLow;
            if (strength <= 65) return Icons.wifiMedium;
            return Icons.wifiHigh;
        }

        const iconName = (root.item.icon || "").toString().toLowerCase();
        if (iconName.includes("100") || iconName.includes("75") || iconName.includes("high") || iconName.includes("excellent"))
            return Icons.wifiHigh;
        if (iconName.includes("50") || iconName.includes("medium") || iconName.includes("good"))
            return Icons.wifiMedium;
        if (iconName.includes("25") || iconName.includes("low") || iconName.includes("weak"))
            return Icons.wifiLow;
        if (iconName.includes("none") || iconName.includes("-00") || iconName.includes("disconnected") || iconName.includes("no-connection"))
            return Icons.wifiNone;
        if (iconName.includes("off") || iconName.includes("disabled"))
            return Icons.wifiOff;

        if (NetworkService.wifiStatus === "connected")
            return Icons.wifiHigh;

        return Icons.wifiNone;
    }

    function filterMenuItems(rawItems) {
        if (!rawItems || !rawItems.length) return [];
        if (!root.isBluetooth) return rawItems;

        const filtered = [];
        let lastWasSeparator = true; // avoid leading separator

        for (let i = 0; i < rawItems.length; i++) {
            const m = rawItems[i];
            if (!m) continue;

            const isSep = m.isSeparator || false;
            const text = (m.text || "").toLowerCase().replace(/[_&…\.]/g, "").trim();

            if (!isSep) {
                // Remove serial port / rfcomm / dun / dialup
                if (text.includes("serial") || text.includes("rfcomm") || text.includes("dun") || text.includes("dialup")) {
                    continue;
                }
                // Remove Blueman legacy configuration and about items
                if (text === "adapters" || text === "local services" || text === "plugins" || text === "help" || text === "exit") {
                    continue;
                }
                filtered.push(m);
                lastWasSeparator = false;
            } else {
                if (!lastWasSeparator) {
                    filtered.push(m);
                    lastWasSeparator = true;
                }
            }
        }

        while (filtered.length > 0 && filtered[filtered.length - 1].isSeparator) {
            filtered.pop();
        }

        return filtered;
    }

    onClicked: event => {
        switch (event.button) {
        case Qt.LeftButton:
            if (isBluetooth) {
                GlobalShortcuts.toggleBluetooth();
            } else if (isWifi) {
                GlobalShortcuts.toggleWifi();
            } else if (isKdeConnect && item.hasMenu) {
                systrayPopup.toggle();
            } else {
                item.activate();
            }
            break;
        case Qt.RightButton:
            if (item.hasMenu) {
                systrayPopup.toggle();
            }
            break;
        }
        event.accepted = true;
    }

    BarPopup {
        id: systrayPopup
        anchorItem: root
        bar: root.bar

        // Use a reasonable width for the menu
        contentWidth: 220
        // Height adapts to content, with a max limit if needed.
        // Must include vertical padding (8 top + 8 bottom = 16)
        contentHeight: Math.min(itemsColumn.implicitHeight + 16, 400)

        popupPadding: 8
        // 8px standard margin + 8px SysTray container padding to ensure correct offset from the main bar
        visualMargin: 16

        // Using QsMenuOpener to access menu items
        QsMenuOpener {
            id: menuOpener
            menu: root.item.menu
        }

        ScrollView {
            anchors.fill: parent
            contentWidth: availableWidth
            clip: true

            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff

            ColumnLayout {
                id: itemsColumn
                width: parent.width
                spacing: 2

                Repeater {
                    model: filterMenuItems(menuOpener.children ? menuOpener.children.values : [])

                    delegate: ColumnLayout {
                        required property var modelData

                        Layout.fillWidth: true
                        spacing: 2

                        property bool submenuExpanded: false

                        SystrayMenuItem {
                            Layout.fillWidth: true

                            textStr: modelData.text || ""
                            iconSource: (modelData.icon || modelData.iconName || "")
                            isImageIcon: iconSource.indexOf("/") !== -1 || iconSource.indexOf(".") !== -1 || iconSource.length > 2
                            isSeparator: modelData.isSeparator || false
                            hasSubmenu: modelData.hasChildren || false
                            expanded: parent.submenuExpanded
                            buttonType: modelData.buttonType || 0
                            checkState: modelData.checkState || 0

                            onClicked: {
                                if (modelData.hasChildren) {
                                    parent.submenuExpanded = !parent.submenuExpanded;
                                } else {
                                    const text = (modelData.text || "").toLowerCase().replace(/[^a-z]/g, "");
                                    if (root.isBluetooth && text.indexOf("device") !== -1) {
                                        GlobalShortcuts.toggleBluetooth(root.bar?.screen?.name);
                                    } else if (root.isWifi && (text.indexOf("editconnection") !== -1 || text.indexOf("connectioneditor") !== -1 || text.indexOf("networksetting") !== -1)) {
                                        GlobalShortcuts.toggleWifi(root.bar?.screen?.name);
                                    } else {
                                        if (modelData.triggered) {
                                            modelData.triggered();
                                        } else if (modelData.activate) {
                                            modelData.activate();
                                        }
                                    }
                                    systrayPopup.close();
                                }
                            }
                        }

                        // Submenu children: uses its own QsMenuOpener to trigger lazy loading
                        ColumnLayout {
                            visible: submenuExpanded && modelData.hasChildren
                            Layout.fillWidth: true
                            spacing: 2

                            QsMenuOpener {
                                id: subMenuOpener
                                menu: modelData.hasChildren ? modelData : null
                            }

                            Repeater {
                                model: filterMenuItems(subMenuOpener.children ? subMenuOpener.children.values : [])

                                delegate: SystrayMenuItem {
                                    required property var modelData

                                    Layout.fillWidth: true
                                    depth: 1

                                    textStr: modelData.text || ""
                                    iconSource: (modelData.icon || modelData.iconName || "")
                                    isImageIcon: iconSource.indexOf("/") !== -1 || iconSource.indexOf(".") !== -1 || iconSource.length > 2
                                    isSeparator: modelData.isSeparator || false
                                    buttonType: modelData.buttonType || 0
                                    checkState: modelData.checkState || 0

                                    onClicked: {
                                        if (modelData.triggered) {
                                            modelData.triggered();
                                        } else if (modelData.activate) {
                                            modelData.activate();
                                        }
                                        systrayPopup.close();
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Text {
        id: btGlyph
        visible: root.isBluetooth
        anchors.centerIn: parent
        font.family: Icons.font
        font.pixelSize: 18
        text: root.bluetoothGlyph
        color: Styling.srItem("overprimary") || Colors.primary
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    WifiIcon {
        visible: root.isWifi
        anchors.centerIn: parent
        iconColor: Styling.srItem("overprimary") || Colors.primary
    }

    Item {
        id: kdeConnectContainer
        visible: root.isKdeConnect
        anchors.centerIn: parent
        width: parent.width
        height: parent.height

        Image {
            id: kdeConnectIcon
            source: {
                const iconPath = (root.item.icon || "").toString();
                return iconPath.length > 0 ? iconPath : "image://icon/kdeconnectindicatordark";
            }
            anchors.fill: parent
            sourceSize: Qt.size(parent.width * 2, parent.height * 2)
            fillMode: Image.PreserveAspectFit
            smooth: true
            visible: false
        }

        ColorOverlay {
            anchors.fill: kdeConnectIcon
            source: kdeConnectIcon
            color: Styling.srItem("overprimary") || Colors.primary
        }
    }

    IconImage {
        id: trayIcon
        visible: !root.isBluetooth && !root.isWifi && !root.isKdeConnect
        source: {
            const iconPath = root.item.icon.toString();
            if (iconPath.includes("spotify")) {
                return Quickshell.iconPath("spotify-client");
            }
            return root.item.icon;
        }
        anchors.centerIn: parent
        width: parent.width
        height: parent.height
        smooth: true
    }

    Tinted {
        visible: !root.isBluetooth && !root.isWifi && !root.isKdeConnect
        sourceItem: trayIcon
        anchors.fill: trayIcon
    }

    StyledToolTip {
        show: root.isHovered
        tooltipText: {
            if (root.isBluetooth) {
                if (!BluetoothService.enabled) return "Bluetooth: Off";
                if (BluetoothService.connectedDevices > 0) return `Bluetooth: Connected (${BluetoothService.connectedDevices})`;
                return "Bluetooth: On";
            }
            if (root.isWifi) {
                if (!NetworkService.wifiEnabled) return "Wi-Fi: Off";
                if (NetworkService.active) return `Wi-Fi: ${NetworkService.active.ssid}`;
                return "Wi-Fi: Disconnected";
            }
            return root.item.tooltipTitle || root.item.title;
        }
        desciription: (root.isBluetooth || root.isWifi) ? "" : (root.item.tooltipDescription || "")
    }

    HoverHandler {
        onHoveredChanged: root.isHovered = hovered
    }
}
