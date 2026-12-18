import QtQuick
import QtQuick.Layouts
import qs.modules.theme
import qs.config

Item {
    id: root
    property string filePath: ""
    property string hunkHeader: "@@ -1,5 +1,5 @@"
    property var diffLines: [] // [{ type: "del", text: "..." }, { type: "add", text: "..." }]
    property bool isCollapsed: false

    implicitWidth: parent ? parent.width : 300
    implicitHeight: diffCol.implicitHeight

    ColumnLayout {
        id: diffCol
        anchors.fill: parent
        spacing: 0

        // Header
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            radius: root.isCollapsed ? Styling.radius(-4) : 6
            color: diffHover.hovered ? Colors.surfaceBright : Colors.surfaceContainer
            border.width: 1
            border.color: Qt.rgba(Colors.primary.r, Colors.primary.g, Colors.primary.b, 0.3)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 8

                Text {
                    text: "←"
                    font.family: "Iosevka Nerd Font Mono, Fira Code, monospace"
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    color: Colors.primary
                }

                Text {
                    text: "Edit " + root.filePath
                    font.family: "Iosevka Nerd Font Mono, Fira Code, monospace"
                    font.pixelSize: 11
                    font.weight: Font.Bold
                    color: Colors.overSurface
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }
            }

            MouseArea {
                id: diffHover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.isCollapsed = !root.isCollapsed
            }
        }

        // Diff Body
        Rectangle {
            Layout.fillWidth: true
            visible: !root.isCollapsed
            implicitHeight: innerCol.implicitHeight
            color: "#060907"
            border.width: 1
            border.color: Qt.rgba(Colors.outlineVariant.r, Colors.outlineVariant.g, Colors.outlineVariant.b, 0.25)
            radius: 6
            clip: true

            ColumnLayout {
                id: innerCol
                anchors.fill: parent
                spacing: 0

                // Hunk header
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 22
                    color: Qt.rgba(Colors.tertiary.r, Colors.tertiary.g, Colors.tertiary.b, 0.2)

                    Text {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        verticalAlignment: Text.AlignVCenter
                        text: root.hunkHeader
                        font.family: "Iosevka Nerd Font Mono, Fira Code, monospace"
                        font.pixelSize: 10
                        color: Colors.tertiary
                    }
                }

                Repeater {
                    model: root.diffLines

                    delegate: Rectangle {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 22
                        property bool isDel: modelData.type === "del"
                        color: isDel ? Qt.rgba(Colors.error.r, Colors.error.g, Colors.error.b, 0.12) : Qt.rgba(Colors.primary.r, Colors.primary.g, Colors.primary.b, 0.12)

                        Text {
                            anchors.fill: parent
                            anchors.leftMargin: 10
                            anchors.rightMargin: 10
                            verticalAlignment: Text.AlignVCenter
                            text: (modelData.type === "del" ? "- " : "+ ") + modelData.text
                            font.family: "Iosevka Nerd Font Mono, Fira Code, monospace"
                            font.pixelSize: 11
                            color: isDel ? Colors.error : Colors.primary
                            elide: Text.ElideRight
                        }
                    }
                }
            }
        }
    }
}
