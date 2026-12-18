import QtQuick
import Quickshell.Widgets
import qs.modules.theme
import qs.config

Item {
    id: root

    property color stripeColor: Colors.criticalRed
    property int stripeWidth: 8
    property int stripeSpacing: 20
    property int animationDuration: 1000
    property bool animationRunning: false

    visible: false
}
