import QtQuick
import qs.modules.widgets.overview
import qs.modules.services
import qs.modules.globals
import qs.config

Item {
    id: root

    property var currentScreen: null
    property bool opened: false

    readonly property bool isScrollingLayout: GlobalStates.compositorLayout === "scrolling"

    Loader {
        id: overviewLoader
        anchors.fill: parent
        active: true
        sourceComponent: root.isScrollingLayout ? scrollingOverviewComponent : standardOverviewComponent
    }

    // GNOME Activities style overview (grid/dwindle layouts)
    Component {
        id: standardOverviewComponent
        Overview {
            width: overviewLoader.width
            height: overviewLoader.height
            currentScreen: root.currentScreen
            opened: root.opened
        }
    }

    // Vertical scrolling layout (kept as-is)
    Component {
        id: scrollingOverviewComponent
        ScrollingOverview {
            anchors.centerIn: parent
            currentScreen: root.currentScreen
        }
    }
}
