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
    visualMargin: (bar?.barPadding ?? 0) - effectiveFrameOffset
    property bool networksExpanded: false
    onIsOpenChanged: if (!isOpen) networksExpanded = false

    // NetworkManager's cached nearby networks, not a new wireless scan.
    readonly property var shownNetworks: (NetworkService.friendlyWifiNetworks || [])
        .filter(ap => ap && (ap.isSaved || ap.active)).slice(0, 5)

    ColumnLayout {
        id: menuColumn
        anchors.fill: parent
        spacing: 2
        SystrayMenuItem {
            Layout.fillWidth: true
            textStr: NetworkService.wifiEnabled ? "Wi-Fi on" : "Wi-Fi off"
            iconSource: NetworkService.wifiEnabled ? Icons.wifiHigh : Icons.wifiOff
            onClicked: NetworkService.toggleWifi()
        }
        SystrayMenuItem { Layout.fillWidth: true; isSeparator: true }
        SystrayMenuItem {
            Layout.fillWidth: true
            textStr: "Saved networks"
            hasSubmenu: true
            expanded: root.networksExpanded
            onClicked: {
                root.networksExpanded = !root.networksExpanded;
                if (root.networksExpanded && NetworkService.wifiEnabled) {
                    NetworkService.update();
                    NetworkService.refreshCachedWifiNetworks();
                }
            }
        }
        Text {
            Layout.fillWidth: true
            Layout.leftMargin: 8
            Layout.rightMargin: 8
            Layout.preferredHeight: 30
            visible: root.networksExpanded && (!NetworkService.wifiEnabled || root.shownNetworks.length === 0)
            verticalAlignment: Text.AlignVCenter
            text: NetworkService.wifiEnabled ? "No saved networks nearby" : "Wi-Fi is off"
            color: Colors.overSurfaceVariant
            font.family: Config.theme.font
            font.pixelSize: Styling.fontSize(0)
            elide: Text.ElideRight
        }
        ListView {
            Layout.fillWidth: true
            Layout.preferredHeight: root.networksExpanded && NetworkService.wifiEnabled ? Math.min(contentHeight, 180) : 0
            visible: root.networksExpanded && NetworkService.wifiEnabled && root.shownNetworks.length > 0
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: root.shownNetworks
            delegate: Button {
                id: networkRow
                required property var modelData
                readonly property bool connecting: NetworkService.wifiConnectTarget === modelData
                width: ListView.view.width
                height: 36
                padding: 0
                enabled: !connecting
                hoverEnabled: true
                background: StyledRect {
                    variant: networkRow.hovered ? "focus" : "transparent"
                    radius: Styling.radius(0)
                }
                contentItem: RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 20
                    anchors.rightMargin: 8
                    spacing: 8
                    Text {
                        text: networkRow.modelData.active ? "●" : "○"
                        color: networkRow.modelData.active ? Colors.primary : Colors.overSurfaceVariant
                        font.pixelSize: 11
                    }
                    Text {
                        Layout.fillWidth: true
                        text: networkRow.modelData.ssid
                        elide: Text.ElideRight
                        font.family: Config.theme.font
                        font.pixelSize: Styling.fontSize(0)
                        color: Colors.overBackground
                    }
                    Text {
                        text: {
                            if (networkRow.connecting) return "Connecting…";
                            if (networkRow.modelData.askingPassword) return "Settings";
                            if (networkRow.hovered) return networkRow.modelData.active ? "Disconnect" : "Connect";
                            return "";
                        }
                        font.family: Config.theme.font
                        font.pixelSize: 11
                        color: Colors.overSurfaceVariant
                    }
                }
                onClicked: {
                    if (modelData.askingPassword) root.openAdvanced();
                    else if (modelData.active) NetworkService.disconnectWifiNetwork();
                    else NetworkService.connectToWifiNetwork(modelData);
                }
            }
        }
        SystrayMenuItem { Layout.fillWidth: true; isSeparator: true }
        SystrayMenuItem {
            Layout.fillWidth: true
            textStr: "Advanced Wi-Fi settings"
            onClicked: root.openAdvanced()
        }
    }
}
