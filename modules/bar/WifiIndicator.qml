pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.modules.services
import qs.modules.globals
import qs.modules.components
import qs.modules.theme
import qs.config

/**
 * Native Wi-Fi bar indicator.
 * Shows connection state and opens the Wi-Fi manager window
 * (GlobalShortcuts.toggleWifi). Independent of nm-applet / systray.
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

    readonly property string glyph: {
        if (NetworkService.ethernet)
            return Icons.ethernet;
        if (!NetworkService.wifiEnabled && NetworkService.wifiStatus === "disabled")
            return Icons.wifiOff;

        const strength = NetworkService.active ? NetworkService.active.signalQuality : NetworkService.networkStrength;
        if (strength > 65) return Icons.wifiHigh;
        if (strength > 25) return Icons.wifiMedium;
        if (strength > 0)  return Icons.wifiLow;
        if (NetworkService.wifiStatus === "connected") return Icons.wifiHigh;
        return Icons.wifiNone;
    }

    Layout.preferredWidth: 36
    Layout.preferredHeight: 36
    Layout.fillWidth: vertical
    Layout.fillHeight: !vertical

    // Keep state in sync even when the manager window is closed.
    Timer {
        interval: 10000
        repeat: true
        running: root.visible
        onTriggered: NetworkService.update()
    }

    StyledToolTip {
        show: root.isHovered
        tooltipText: {
            if (NetworkService.ethernet) return "Ethernet: Connected";
            if (!NetworkService.wifiEnabled) return "Wi-Fi: Disabled";
            if (NetworkService.active) return `Wi-Fi: ${NetworkService.active.ssid} (${NetworkService.active.signalQuality}%)`;
            return "Wi-Fi: Disconnected";
        }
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
            color: !NetworkService.wifiEnabled ? Qt.rgba(Colors.overBackground.r, Colors.overBackground.g, Colors.overBackground.b, 0.5) : (Styling.srItem("overprimary") || Colors.primary)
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
                GlobalShortcuts.toggleWifi(root.bar && root.bar.screen ? root.bar.screen.name : undefined);
            } else if (quickMenu.isOpen) {
                quickMenu.close();
            } else {
                NetworkService.update();
                quickMenu.open();
            }
        }
    }

    WifiQuickMenu {
        id: quickMenu
        anchorItem: buttonBg
        bar: root.bar
        onIsOpenChanged: root.bar.wifiMenuOpen = isOpen
        openAdvanced: () => {
            quickMenu.close();
            if (!GlobalStates.wifiWindowVisible)
                GlobalShortcuts.toggleWifi(root.bar && root.bar.screen ? root.bar.screen.name : undefined);
        }
    }
    Component.onDestruction: {
        if (root.bar) root.bar.wifiMenuOpen = false;
    }
}
