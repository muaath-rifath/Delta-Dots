pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.modules.theme
import qs.modules.components
import qs.config

StyledRect {
    id: root

    property string title: ""
    default property alias content: contentLayout.data

    variant: "pane"
    Layout.fillWidth: true
    radius: Styling.radius(0)
    implicitHeight: contentLayout.implicitHeight + 28

    ColumnLayout {
        id: contentLayout
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 14
        spacing: 12

        Text {
            id: titleText
            text: root.title
            font.family: Config.theme.font
            font.pixelSize: Styling.fontSize(-1)
            font.weight: Font.DemiBold
            color: Colors.overSurfaceVariant
            visible: root.title !== ""
            Layout.fillWidth: true
            Layout.bottomMargin: 2
        }
    }
}
