import QtQuick 2.15
import QtGraphicalEffects 1.15

Item {
    id: root

    property string font: "Roboto Condensed"
    property string iconFont: "Phosphor"
    property color surfaceColor: "#0f1512"
    property color surfaceBrightColor: "#353b37"
    property color primaryColor: "#8cd5b4"
    property color textColor: "#dee4de"
    property string title: "Hyprland"

    implicitWidth: notchPill.width
    implicitHeight: 32

    Rectangle {
        id: notchPill
        width: contentRow.width + 24
        height: 32
        radius: height / 2
        color: root.surfaceColor
        border.color: root.surfaceBrightColor
        border.width: 1

        Row {
            id: contentRow
            anchors.centerIn: parent
            spacing: 8

            // Pulsing dot
            Rectangle {
                width: 7
                height: 7
                radius: 3.5
                color: root.primaryColor
                anchors.verticalCenter: parent.verticalCenter

                SequentialAnimation on opacity {
                    loops: Animation.Infinite
                    NumberAnimation { from: 0.4; to: 1.0; duration: 1200; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 1.0; to: 0.4; duration: 1200; easing.type: Easing.InOutSine }
                }
            }

            Text {
                text: root.title
                font.family: root.font
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: root.textColor
                anchors.verticalCenter: parent.verticalCenter
            }
        }
    }

    DropShadow {
        anchors.fill: notchPill
        source: notchPill
        horizontalOffset: 0
        verticalOffset: 3
        radius: 10
        samples: 10
        color: "#50000000"
        cached: true
    }
}
