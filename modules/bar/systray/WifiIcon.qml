import QtQuick
import QtQuick.Shapes
import qs.modules.theme
import qs.modules.services
import qs.config

Item {
    id: root

    property color iconColor: Styling.srItem("overprimary") || Colors.primary
    property string status: NetworkService.wifiStatus
    property int strength: NetworkService.networkStrength
    property bool isEthernet: NetworkService.ethernet
    property bool wifiEnabled: NetworkService.wifiEnabled

    implicitWidth: 20
    implicitHeight: 20

    // Ethernet glyph fallback if wired
    Text {
        visible: root.isEthernet
        anchors.centerIn: parent
        font.family: Icons.font
        font.pixelSize: 18
        text: Icons.ethernet
        color: root.iconColor
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }

    Item {
        id: wifiContainer
        visible: !root.isEthernet
        anchors.fill: parent
        scale: 0.90
        transformOrigin: Item.Center

        readonly property bool isOff: !root.wifiEnabled || root.status === "disabled"
        readonly property bool isConnected: root.status === "connected"
        readonly property int effStrength: (root.strength > 0) ? root.strength : (isConnected ? 80 : 0)

        // Arc opacities based on strength
        readonly property real arc1Opacity: isOff ? 0.35 : (isConnected ? 1.0 : 0.25)
        readonly property real arc2Opacity: isOff ? 0.2 : (isConnected && effStrength > 25 ? 1.0 : 0.2)
        readonly property real arc3Opacity: isOff ? 0.2 : (isConnected && effStrength > 60 ? 1.0 : 0.2)

        Shape {
            id: wifiShape
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer

            // Base dot
            ShapePath {
                fillColor: wifiContainer.isOff ? Qt.rgba(root.iconColor.r, root.iconColor.g, root.iconColor.b, 0.4) : root.iconColor
                strokeColor: "transparent"

                PathAngleArc {
                    centerX: 10
                    centerY: 15.5
                    radiusX: 1.6
                    radiusY: 1.6
                    startAngle: 0
                    sweepAngle: 360
                }
            }

            // Inner Arc (Low)
            ShapePath {
                strokeColor: Qt.rgba(root.iconColor.r, root.iconColor.g, root.iconColor.b, wifiContainer.arc1Opacity)
                strokeWidth: 2.3
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin

                PathAngleArc {
                    centerX: 10
                    centerY: 15.5
                    radiusX: 4.6
                    radiusY: 4.6
                    startAngle: 225
                    sweepAngle: 90
                }
            }

            // Middle Arc (Medium)
            ShapePath {
                strokeColor: Qt.rgba(root.iconColor.r, root.iconColor.g, root.iconColor.b, wifiContainer.arc2Opacity)
                strokeWidth: 2.3
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin

                PathAngleArc {
                    centerX: 10
                    centerY: 15.5
                    radiusX: 8.2
                    radiusY: 8.2
                    startAngle: 225
                    sweepAngle: 90
                }
            }

            // Outer Arc (High)
            ShapePath {
                strokeColor: Qt.rgba(root.iconColor.r, root.iconColor.g, root.iconColor.b, wifiContainer.arc3Opacity)
                strokeWidth: 2.3
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin

                PathAngleArc {
                    centerX: 10
                    centerY: 15.5
                    radiusX: 11.8
                    radiusY: 11.8
                    startAngle: 225
                    sweepAngle: 90
                }
            }

            // Diagonal slash if Wi-Fi is turned off
            ShapePath {
                strokeColor: wifiContainer.isOff ? root.iconColor : "transparent"
                strokeWidth: 2.2
                fillColor: "transparent"
                capStyle: ShapePath.RoundCap
                joinStyle: ShapePath.RoundJoin
                startX: 3.5
                startY: 4.5

                PathLine {
                    x: 16.5
                    y: 17.5
                }
            }
        }
    }
}
