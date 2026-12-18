pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.modules.services
import qs.modules.globals
import qs.modules.components
import qs.modules.theme
import qs.config

/**
 * Native Bluetooth bar indicator.
 * Shows adapter/connection state and opens the quick menu or full manager.
 */
Item {
    id: root

    required property var bar

    property bool vertical: bar.orientation === "vertical"
    property bool isHovered: false
    property bool layerEnabled: true

    property real radius: 0
    property real startRadius: radius
    property real endRadius: radius

    readonly property bool isOff: !BluetoothService.enabled
    readonly property bool isConnected: BluetoothService.connected || BluetoothService.connectedDevices > 0

    readonly property string glyph: {
        if (!BluetoothService.enabled)
            return Icons.bluetoothOff;
        if (root.isConnected)
            return Icons.bluetoothConnected;
        return Icons.bluetooth;
    }

    Layout.preferredWidth: 36
    Layout.preferredHeight: 36
    Layout.fillWidth: vertical
    Layout.fillHeight: !vertical

    // Keep the icon in sync even when the manager window / dashboard is closed.
    Timer {
        interval: 10000
        repeat: true
        running: root.visible
        onTriggered: BluetoothService.updateStatus()
    }

    HoverHandler {
        onHoveredChanged: root.isHovered = hovered
    }

    StyledRect {
        id: buttonBg
        variant: "bg"
        anchors.fill: parent
        enableShadow: root.layerEnabled

        topLeftRadius: root.vertical ? root.startRadius : root.startRadius
        topRightRadius: root.vertical ? root.startRadius : root.endRadius
        bottomLeftRadius: root.vertical ? root.endRadius : root.startRadius
        bottomRightRadius: root.vertical ? root.endRadius : root.endRadius

        Rectangle {
            anchors.fill: parent
            color: Styling.srItem("overprimary")
            opacity: root.isHovered ? 0.25 : 0
            radius: parent.radius ?? 0

            Behavior on opacity {
                enabled: Config.animDuration > 0
                NumberAnimation {
                    duration: Config.animDuration / 2
                }
            }
        }

        Text {
            anchors.centerIn: parent
            font.family: Icons.font
            font.pixelSize: 18
            text: root.glyph
            color: root.isOff ? Qt.rgba(Colors.overBackground.r, Colors.overBackground.g, Colors.overBackground.b, 0.5) : (Styling.srItem("overprimary") || Colors.primary)
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => {
            if (mouse.button === Qt.RightButton) {
                quickMenu.close();
                GlobalShortcuts.toggleBluetooth(root.bar && root.bar.screen ? root.bar.screen.name : undefined);
            } else if (quickMenu.isOpen) {
                quickMenu.close();
            } else {
                BluetoothService.initialize();
                BluetoothService.updateDevices();
                quickMenu.open();
            }
        }
    }

    BluetoothQuickMenu {
        id: quickMenu
        anchorItem: buttonBg
        bar: root.bar
        onIsOpenChanged: root.bar.bluetoothMenuOpen = isOpen
        openAdvanced: () => {
            quickMenu.close();
            if (!GlobalStates.bluetoothWindowVisible)
                GlobalShortcuts.toggleBluetooth(root.bar && root.bar.screen ? root.bar.screen.name : undefined);
        }
    }
    Component.onDestruction: {
        if (root.bar) root.bar.bluetoothMenuOpen = false;
    }
}
