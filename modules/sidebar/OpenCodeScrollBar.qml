import QtQuick
import QtQuick.Controls
import qs.modules.theme

ScrollBar {
    id: root
    policy: ScrollBar.AsNeeded
    implicitWidth: 12
    minimumSize: 0.06
    visible: size < 1.0 && size > 0
    opacity: visible ? 1 : 0
    background: Rectangle {
        x: (parent.width - width) / 2
        width: 4
        radius: 2
        color: Qt.rgba(Colors.outlineVariant.r, Colors.outlineVariant.g, Colors.outlineVariant.b, 0.35)
    }
    contentItem: Rectangle {
        implicitWidth: 6
        radius: width / 2
        color: root.pressed || root.hovered ? Colors.primary : Colors.outline
    }
}
