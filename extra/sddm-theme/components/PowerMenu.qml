import QtQuick 2.15
import QtGraphicalEffects 1.15

Item {
    id: root

    property string iconFont: "Phosphor"
    property color surfaceColor: "#0f1512"
    property color surfaceBrightColor: "#353b37"
    property color textColor: "#dee4de"
    property color errorColor: "#ffb4ab"
    property color errorContainerColor: "#93000a"

    property bool isActive: false
    signal togglePowerMode

    implicitWidth: powerBtn.width
    implicitHeight: 36

    // Bar button on top-right
    Rectangle {
        id: powerBtn
        width: 36
        height: 36
        radius: height / 2
        color: (root.isActive || powerMouse.containsMouse) ? root.surfaceBrightColor : root.surfaceColor
        border.color: root.surfaceBrightColor
        border.width: 1

        Behavior on color { ColorAnimation { duration: 150 } }

        Text {
            anchors.centerIn: parent
            text: "\ue3da" // Phosphor power
            font.family: root.iconFont
            font.pixelSize: 18
            color: (root.isActive || powerMouse.containsMouse) ? root.errorColor : root.textColor
        }

        MouseArea {
            id: powerMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.togglePowerMode()
        }
    }

    DropShadow {
        anchors.fill: powerBtn
        source: powerBtn
        horizontalOffset: 0
        verticalOffset: 3
        radius: 10
        samples: 10
        color: "#50000000"
        cached: true
    }
}
