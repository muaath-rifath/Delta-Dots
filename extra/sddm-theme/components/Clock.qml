import QtQuick 2.15
import QtGraphicalEffects 1.15

Item {
    id: root

    property string clockFont: "League Gothic"
    property string textFont: "Roboto Condensed"
    property color primaryFixedColor: "#a7f2cf"
    property color primaryFixedDimColor: "#8cd5b4"
    property color textColor: "#dee4de"
    property bool is12Hour: true
    property bool showDate: true
    property string dateFormat: "dddd, MMMM d"

    property date currentTime: new Date()

    implicitWidth: clockRow.width
    implicitHeight: hoursText.height + (hoursText.height * 0.5) + (showDate ? dateText.height + 20 : 0)

    Timer {
        interval: 1000
        running: true
        repeat: true
        onTriggered: root.currentTime = new Date()
    }

    Item {
        id: clockGroup
        width: clockRow.width
        height: hoursText.height + (hoursText.height * 0.5)
        anchors.horizontalCenter: parent.horizontalCenter

        Row {
            id: clockRow
            spacing: 0
            anchors.top: parent.top

            // Hours
            Text {
                id: hoursText
                text: root.is12Hour ? 
                      (root.currentTime.getHours() % 12 || 12).toString() : 
                      Qt.formatTime(root.currentTime, "hh")
                font.family: root.clockFont
                font.pixelSize: 220
                color: root.primaryFixedColor
                antialiasing: true
                renderType: Text.NativeRendering
            }

            // Minutes (staggered down)
            Text {
                id: minutesText
                text: Qt.formatTime(root.currentTime, "mm")
                font.family: root.clockFont
                font.pixelSize: 220
                color: root.primaryFixedDimColor
                antialiasing: true
                renderType: Text.NativeRendering
                anchors.top: hoursText.top
                anchors.topMargin: hoursText.height * 0.45
            }

            // AM/PM indicator
            Text {
                id: amPmText
                visible: root.is12Hour
                text: Qt.formatTime(root.currentTime, "ap").toLowerCase()
                font.family: root.clockFont
                font.pixelSize: 90
                color: root.primaryFixedColor
                antialiasing: true
                renderType: Text.NativeRendering
                anchors.top: hoursText.top
                anchors.topMargin: hoursText.height * 0.35
            }
        }

        DropShadow {
            anchors.fill: clockRow
            source: clockRow
            horizontalOffset: 0
            verticalOffset: 6
            radius: 16
            samples: 16
            color: "#60000000"
            cached: true
        }
    }

    // Date
    Text {
        id: dateText
        visible: root.showDate
        anchors.top: clockGroup.bottom
        anchors.topMargin: 12
        anchors.horizontalCenter: parent.horizontalCenter
        text: Qt.formatDate(root.currentTime, root.dateFormat)
        font.family: root.textFont
        font.pixelSize: 18
        font.weight: Font.DemiBold
        color: root.textColor
        opacity: 0.85
        antialiasing: true
        renderType: Text.NativeRendering
    }
}
