import QtQuick
import QtQuick.Layouts
import qs.modules.theme
import qs.config

Item {
    id: root
    property string command: ""
    property string output: ""
    property string badgeText: "✓ ok"
    property string badgeType: "success" // "success", "error", "warn"
    property bool isCollapsed: false

    implicitWidth: parent ? parent.width : 300
    implicitHeight: col.implicitHeight

    ColumnLayout {
        id: col
        anchors.fill: parent
        spacing: 0

        // Command Header Bar
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 30
            radius: root.isCollapsed ? Styling.radius(-4) : 6
            color: cmdHover.hovered ? Colors.surfaceBright : Colors.surfaceContainer
            border.width: 1
            border.color: Qt.rgba(Colors.outlineVariant.r, Colors.outlineVariant.g, Colors.outlineVariant.b, 0.4)

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 6

                Text {
                    text: "$"
                    font.family: "Iosevka Nerd Font Mono, Fira Code, monospace"
                    font.pixelSize: 12
                    font.weight: Font.Bold
                    color: Colors.primary
                }

                Text {
                    text: root.command
                    font.family: "Iosevka Nerd Font Mono, Fira Code, monospace"
                    font.pixelSize: 11
                    color: Colors.overSurface
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                }

                Rectangle {
                    visible: root.badgeText !== ""
                    Layout.preferredHeight: 18
                    width: badgeLabel.implicitWidth + 12
                    radius: 4
                    color: {
                        if (root.badgeType === "error") return Qt.rgba(Colors.error.r, Colors.error.g, Colors.error.b, 0.15);
                        if (root.badgeType === "warn") return Qt.rgba(1, 0.8, 0.4, 0.15);
                        return Qt.rgba(Colors.primary.r, Colors.primary.g, Colors.primary.b, 0.14);
                    }
                    border.width: root.badgeType === "error" ? 1 : 0
                    border.color: Colors.error

                    Text {
                        id: badgeLabel
                        anchors.centerIn: parent
                        text: root.badgeText
                        font.family: Config.theme.font
                        font.pixelSize: 10
                        font.weight: Font.Bold
                        color: {
                            if (root.badgeType === "error") return Colors.error;
                            if (root.badgeType === "warn") return "#ffcc80";
                            return Colors.primary;
                        }
                    }
                }
            }

            MouseArea {
                id: cmdHover
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.isCollapsed = !root.isCollapsed
            }
        }

        // Terminal Output Box
        Rectangle {
            Layout.fillWidth: true
            visible: !root.isCollapsed && root.output !== ""
            implicitHeight: Math.min(160, outText.implicitHeight + 16)
            color: "#060907"
            border.width: 1
            border.color: Qt.rgba(Colors.outlineVariant.r, Colors.outlineVariant.g, Colors.outlineVariant.b, 0.25)
            radius: 6
            clip: true

            Flickable {
                anchors.fill: parent
                contentWidth: outText.width
                contentHeight: outText.implicitHeight + 16
                flickableDirection: Flickable.VerticalFlick
                boundsBehavior: Flickable.StopAtBounds

                Text {
                    id: outText
                    x: 10
                    y: 8
                    width: parent.width - 20
                    text: root.output
                    font.family: "Iosevka Nerd Font Mono, Fira Code, monospace"
                    font.pixelSize: 11
                    lineHeight: 1.45
                    color: root.badgeType === "error" ? Colors.error : "#a7f2cf"
                    wrapMode: Text.Wrap
                }
            }
        }
    }
}
