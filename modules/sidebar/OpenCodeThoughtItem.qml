import QtQuick
import QtQuick.Layouts
import qs.modules.theme
import qs.config

Item {
    id: root
    property string durationText: "5.9s"
    property string reasoningText: ""
    property bool isOpen: false

    implicitWidth: parent ? parent.width : 300
    implicitHeight: mainCol.implicitHeight

    ColumnLayout {
        id: mainCol
        anchors.fill: parent
        spacing: 0

        // Toggle Bar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 28
            radius: root.isOpen ? 6 : Styling.radius(-4)
            color: thoughtHover.hovered ? Qt.rgba(Colors.tertiary.r, Colors.tertiary.g, Colors.tertiary.b, 0.18) : Qt.rgba(Colors.tertiary.r, Colors.tertiary.g, Colors.tertiary.b, 0.12)
            border.width: 1
            border.color: Qt.rgba(Colors.tertiary.r, Colors.tertiary.g, Colors.tertiary.b, 0.25)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 6

                Text {
                    text: root.isOpen ? "-" : "+"
                    font.family: "Iosevka Nerd Font Mono, Fira Code, monospace"
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    color: Colors.tertiary
                }

                Text {
                    text: "Thought · " + root.durationText
                    font.family: "Iosevka Nerd Font Mono, Fira Code, monospace"
                    font.pixelSize: 11
                    font.weight: Font.Medium
                    color: Colors.tertiary
                }
            }

            MouseArea {
                id: thoughtHover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.isOpen = !root.isOpen
            }
        }

        // Expanded Reasoning Body
        Rectangle {
            Layout.fillWidth: true
            visible: root.isOpen
            implicitHeight: reasonText.implicitHeight + 16
            color: Qt.rgba(Colors.surface.r, Colors.surface.g, Colors.surface.b, 0.5)
            border.width: 1
            border.color: Qt.rgba(Colors.tertiary.r, Colors.tertiary.g, Colors.tertiary.b, 0.15)
            radius: 6

            Text {
                id: reasonText
                anchors.fill: parent
                anchors.margins: 10
                text: root.reasoningText
                font.family: Config.theme.font
                font.pixelSize: Styling.fontSize(-3)
                font.italic: true
                color: Colors.overSurfaceVariant
                wrapMode: Text.Wrap
            }
        }
    }
}
