import QtQuick 2.15

Item {
    id: root
    anchors.fill: parent
    z: 9998

    property int margin: 8
    property int radius: 16
    property int thickness: 2
    property color color: "#8cd5b4"
    property real glowOpacity: 0.85

    Rectangle {
        anchors.fill: parent
        anchors.margins: root.margin
        radius: root.radius
        color: "transparent"
        border.color: root.color
        border.width: root.thickness
        opacity: root.glowOpacity
    }
}
