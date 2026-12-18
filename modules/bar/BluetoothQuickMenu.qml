pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.modules.services
import qs.modules.components
import qs.modules.theme
import qs.config
import "systray"

BarPopup {
    id: root
    required property var openAdvanced
    popupPadding: 8
    contentWidth: 220
    contentHeight: menuColumn.implicitHeight + popupPadding * 2
    // Place the visible popup edge against the bar, accounting for its inner padding.
    visualMargin: (bar?.barPadding ?? 0) - effectiveFrameOffset
    property bool pairedExpanded: false
    onIsOpenChanged: if (!isOpen) pairedExpanded = false

    readonly property var shownDevices: {
        const order = BluetoothService.pairedRecency;
        return (BluetoothService.friendlyDeviceList || []).filter(d => d && d.paired).slice().sort((a, b) => {
            const ai = order.indexOf(a.address.toUpperCase());
            const bi = order.indexOf(b.address.toUpperCase());
            if (ai < 0 && bi < 0) return (a.displayName || "").localeCompare(b.displayName || "");
            if (ai < 0) return 1;
            if (bi < 0) return -1;
            return ai - bi;
        }).slice(0, 5);
    }

    ColumnLayout {
        id: menuColumn
        anchors.fill: parent
        spacing: 2

        SystrayMenuItem {
            Layout.fillWidth: true
            textStr: BluetoothService.enabled ? "Bluetooth on" : "Bluetooth off"
            iconSource: BluetoothService.enabled ? Icons.bluetooth : Icons.bluetoothOff
            onClicked: BluetoothService.setEnabled(!BluetoothService.enabled)
        }
        SystrayMenuItem {
            Layout.fillWidth: true
            isSeparator: true
        }

        SystrayMenuItem {
            Layout.fillWidth: true
            textStr: "Paired devices"
            hasSubmenu: true
            expanded: root.pairedExpanded
            onClicked: {
                root.pairedExpanded = !root.pairedExpanded;
                if (root.pairedExpanded) BluetoothService.updateDevices();
            }
        }

        Text {
            Layout.fillWidth: true
            Layout.leftMargin: 8
            Layout.rightMargin: 8
            Layout.preferredHeight: 30
            visible: root.pairedExpanded && (!BluetoothService.enabled || root.shownDevices.length === 0)
            verticalAlignment: Text.AlignVCenter
            text: !BluetoothService.enabled ? "Bluetooth is off" : "No paired devices"
            color: Colors.overSurfaceVariant
            font.family: Config.theme.font
            font.pixelSize: Styling.fontSize(0)
            elide: Text.ElideRight
        }

        ListView {
            id: deviceList
            Layout.fillWidth: true
            Layout.preferredHeight: root.pairedExpanded && BluetoothService.enabled ? Math.min(contentHeight, 180) : 0
            visible: root.pairedExpanded && BluetoothService.enabled && root.shownDevices.length > 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.shownDevices
            delegate: Button {
                id: deviceRow
                required property var modelData
                width: ListView.view.width
                height: 36
                padding: 0
                enabled: !modelData.stoppingConnection
                hoverEnabled: true
                background: StyledRect {
                    variant: deviceRow.hovered ? "focus" : "transparent"
                    radius: Styling.radius(0)
                }
                contentItem: RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 20
                    anchors.rightMargin: 8
                    spacing: 8
                    Text {
                        text: deviceRow.modelData.connected ? "●" : "○"
                        color: deviceRow.modelData.connected ? Colors.primary : Colors.overSurfaceVariant
                        font.pixelSize: 11
                    }
                    Text {
                        Layout.fillWidth: true
                        text: deviceRow.modelData.displayName
                        elide: Text.ElideRight
                        font.family: Config.theme.font
                        font.pixelSize: Styling.fontSize(0)
                        color: Colors.overBackground
                    }
                    Text {
                        readonly property var device: deviceRow.modelData
                        text: {
                            if (device.stoppingConnection) return "Stopping…";
                            if (device.connecting) return "Stop";
                            if (deviceRow.hovered) return device.connected ? "Disconnect" : "Connect";
                            if (device.lastError) return "Failed";
                            if (device.connected && device.batteryAvailable) return `${device.battery}%`;
                            return "";
                        }
                        font.family: Config.theme.font
                        font.pixelSize: 11
                        color: device.lastError && !deviceRow.hovered ? Colors.error : Colors.overSurfaceVariant
                    }
                }
                ToolTip.visible: hovered && !!modelData.lastError
                ToolTip.text: modelData.lastError
                onClicked: {
                    if (modelData.connecting) modelData.stopConnecting();
                    else if (modelData.connected) modelData.disconnect();
                    else modelData.connect();
                }
            }
        }
        SystrayMenuItem {
            Layout.fillWidth: true
            isSeparator: true
        }
        SystrayMenuItem {
            Layout.fillWidth: true
            textStr: "Advanced Bluetooth settings"
            onClicked: root.openAdvanced()
        }
    }
}
