pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Wayland
import qs.modules.globals
import qs.modules.theme
import qs.modules.services
import qs.modules.components
import qs.modules.bar.workspaces
import qs.config

// Window preview inside the overview's current-workspace layer.
Item {
    id: root

    property var overview: null
    property var windowData
    property var monitorData: null

    property var toplevel: null

    Timer {
        id: retryTimer
        interval: 100
        repeat: false
        onTriggered: {
            if (root.active && !root.toplevel) {
                root.updateToplevel();
            }
        }
    }

    function updateToplevel() {
        if (!active || !windowData) {
            toplevel = null;
            return;
        }
        const cls = (windowData.class || windowData.initialClass || "").toLowerCase();
        if (!cls) {
            toplevel = null;
            return;
        }
        const toplevels = ToplevelManager.toplevels.values || [];
        const candidates = toplevels.filter(t => {
            if (!t) return false;
            const appId = (t.appId || "").toLowerCase();
            return appId === cls || appId.includes(cls) || cls.includes(appId);
        });
        if (candidates.length === 0) {
            toplevel = null;
            if (active) retryTimer.restart();
            return;
        }
        if (candidates.length === 1) {
            toplevel = candidates[0];
            return;
        }
        toplevel = candidates.find(t => t && t.title === (windowData.title || "")) || candidates[0];
    }

    Connections {
        target: ToplevelManager.toplevels
        function onObjectInsertedPost() {
            root.updateToplevel();
        }
        function onObjectRemovedPost() {
            root.updateToplevel();
        }
    }

    onActiveChanged: {
        updateToplevel();
        if (active && !toplevel) {
            retryTimer.restart();
        }
    }
    onWindowDataChanged: updateToplevel()
    Component.onCompleted: updateToplevel()

    // The parent workspace layer is scaled as a whole, so windows live at
    // their real desktop coordinates here (scale = 1).
    property real scale: 1
    property real xOffset: 0
    property real yOffset: 0
    property real availableWidth: 100
    property real availableHeight: 100

    // Only capture live previews while this screen's overview is visible.
    property bool active: false

    property bool hovered: false
    property bool pressed: false
    property bool dragged: false

    readonly property real initX: Math.round((windowData?.at?.[0] || 0) - (monitorData?.x || 0) + xOffset)
    readonly property real initY: Math.round((windowData?.at?.[1] || 0) - (monitorData?.y || 0) + yOffset)
    readonly property real targetWindowWidth: Math.max(1, Math.round((windowData?.size?.[0] || 100) * scale))
    readonly property real targetWindowHeight: Math.max(1, Math.round((windowData?.size?.[1] || 100) * scale))
    readonly property bool compactMode: targetWindowHeight < 60 || targetWindowWidth < 60
    readonly property string iconPath: AppSearch.guessIcon(windowData?.class || "")
    readonly property int calculatedRadius: Styling.radius(-2)

    signal windowClicked
    signal windowClosed

    x: initX
    y: initY
    width: targetWindowWidth
    height: targetWindowHeight
    z: (Drag.active || pressed) ? 99999 : 1
    clip: true

    Drag.active: false
    Drag.hotSpot.x: width / 2
    Drag.hotSpot.y: height / 2

    Behavior on x {
        enabled: Config.animDuration > 0 && !root.Drag.active
        NumberAnimation {
            duration: Config.animDuration
            easing.type: Easing.OutQuart
        }
    }
    Behavior on y {
        enabled: Config.animDuration > 0 && !root.Drag.active
        NumberAnimation {
            duration: Config.animDuration
            easing.type: Easing.OutQuart
        }
    }
    Behavior on width {
        enabled: Config.animDuration > 0
        NumberAnimation {
            duration: Config.animDuration
            easing.type: Easing.OutQuart
        }
    }
    Behavior on height {
        enabled: Config.animDuration > 0
        NumberAnimation {
            duration: Config.animDuration
            easing.type: Easing.OutQuart
        }
    }

    ClippingRectangle {
        anchors.fill: parent
        radius: root.calculatedRadius
        antialiasing: true
        color: Qt.rgba(Colors.background.r, Colors.background.g, Colors.background.b, 0.35)
        border.color: "transparent"
        border.width: 0

        ScreencopyView {
            id: windowPreview
            anchors.fill: parent
            captureSource: Config.performance.windowPreview && root.active ? root.toplevel : null
            live: root.active
            visible: Config.performance.windowPreview
        }
    }

    // Placeholder when there's no live preview
    Rectangle {
        id: previewBackground
        anchors.fill: parent
        radius: root.calculatedRadius
        color: pressed ? Colors.surfaceBright : hovered ? Colors.surface : Qt.rgba(Colors.background.r, Colors.background.g, Colors.background.b, 0.45)
        border.color: Styling.srItem("overprimary")
        border.width: hovered ? 2 : 0
        visible: !Config.performance.windowPreview || !windowPreview.hasContent
        z: 0

        Behavior on color {
            enabled: Config.animDuration > 0
            ColorAnimation {
                duration: Config.animDuration / 2
            }
        }

        Behavior on border.width {
            enabled: Config.animDuration > 0
            NumberAnimation {
                duration: Config.animDuration / 2
            }
        }
    }

    Image {
        id: windowIcon
        mipmap: true
        readonly property real iconSize: Math.round(Math.min(root.targetWindowWidth, root.targetWindowHeight) * (root.compactMode ? 0.6 : 0.3))
        anchors.centerIn: parent
        width: iconSize
        height: iconSize
        source: Quickshell.iconPath(root.iconPath, "image-missing")
        sourceSize: Qt.size(iconSize, iconSize)
        asynchronous: true
        visible: !Config.performance.windowPreview || !windowPreview.hasContent
        z: 10
    }

    // Window frame / border around the application (GNOME Activities style)
    Rectangle {
        id: windowFrame
        anchors.fill: parent
        radius: root.calculatedRadius
        color: root.pressed ? Qt.rgba(Colors.surfaceContainerHighest.r, Colors.surfaceContainerHighest.g, Colors.surfaceContainerHighest.b, 0.35)
                            : root.hovered ? Qt.rgba(Colors.surfaceContainer.r, Colors.surfaceContainer.g, Colors.surfaceContainer.b, 0.12)
                            : "transparent"
        border.color: (root.hovered || root.pressed)
                      ? Styling.srItem("overprimary")
                      : (root.windowData?.is_focused
                         ? Styling.srItem("overprimary")
                         : Qt.rgba(Colors.outline.r, Colors.outline.g, Colors.outline.b, 0.45))
        border.width: (root.hovered || root.pressed) ? 3 : (root.windowData?.is_focused ? 2 : 1.5)
        z: 5

        Behavior on border.width {
            enabled: Config.animDuration > 0
            NumberAnimation {
                duration: Config.animDuration / 2
            }
        }

        Behavior on border.color {
            enabled: Config.animDuration > 0
            ColorAnimation {
                duration: Config.animDuration / 2
            }
        }
    }

    // Small app icon in the corner
    Image {
        mipmap: true
        visible: !root.compactMode
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        anchors.margins: 6
        width: 18
        height: 18
        source: Quickshell.iconPath(root.iconPath, "image-missing")
        sourceSize: Qt.size(18, 18)
        asynchronous: true
        opacity: 0.9
        z: 10
    }

    // GNOME style close button (✕) on top right
    Rectangle {
        id: closeButton
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.margins: 6
        width: 22
        height: 22
        radius: 11
        color: closeMouseArea.containsMouse ? Colors.error : Qt.rgba(Colors.surfaceContainerHighest.r, Colors.surfaceContainerHighest.g, Colors.surfaceContainerHighest.b, 0.85)
        visible: (root.hovered || closeMouseArea.containsMouse) && !root.compactMode && root.windowData
        opacity: (root.hovered || closeMouseArea.containsMouse) ? 1 : 0
        z: 20

        Behavior on opacity {
            enabled: Config.animDuration > 0
            NumberAnimation {
                duration: 120
            }
        }

        Text {
            anchors.centerIn: parent
            text: "✕"
            color: closeMouseArea.containsMouse ? (Colors.overError || "#ffffff") : (Colors.overSurface || Colors.text || "#ffffff")
            font.pixelSize: 11
            font.bold: true
        }

        MouseArea {
            id: closeMouseArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (root.windowData)
                    root.windowClosed();
            }
        }
    }

    MouseArea {
        id: dragArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton
        drag.target: parent

        onEntered: root.hovered = true
        onExited: root.hovered = false

        onPressed: mouse => {
            if (mouse.button !== Qt.LeftButton)
                return;
            root.pressed = true;
            root.dragged = false;
            root.Drag.active = true;
            root.Drag.source = root;
        }

        onPositionChanged: {
            if (root.Drag.active && (Math.abs(root.x - root.initX) > 3 || Math.abs(root.y - root.initY) > 3))
                root.dragged = true;
        }

        onReleased: mouse => {
            if (mouse.button !== Qt.LeftButton)
                return;

            const moved = root.dragged;
            const targetWorkspace = root.overview ? root.overview.draggingTargetWorkspace : -1;

            root.pressed = false;
            root.Drag.active = false;

            if (moved) {
                if (targetWorkspace !== -1 && root.windowData && targetWorkspace !== root.windowData.workspace.id) {
                    if (!Config.workspaces.dynamic && targetWorkspace > (Config.workspaces.shown || 1)) {
                        Config.workspaces.shown = targetWorkspace;
                    }
                    AxctlService.dispatch(`movetoworkspacesilent ${targetWorkspace}, address:${root.windowData.address}`);
                    CompositorData.updateWindowList();
                } else if (root.windowData?.floating && root.availableWidth > 0 && root.availableHeight > 0) {
                    const percentageX = Math.round(((root.x - root.xOffset) / root.availableWidth) * 100);
                    const percentageY = Math.round(((root.y - root.yOffset) / root.availableHeight) * 100);
                    AxctlService.dispatch(`movewindowpixel exact ${percentageX}% ${percentageY}%, address:${root.windowData.address}`);
                    CompositorData.updateWindowList();
                }
            }

            root.x = root.initX;
            root.y = root.initY;

            if (root.overview)
                root.overview.draggingTargetWorkspace = -1;
        }

        onClicked: mouse => {
            if (!root.windowData || root.dragged)
                return;
            if (mouse.button === Qt.LeftButton)
                root.windowClicked();
            else if (mouse.button === Qt.MiddleButton)
                root.windowClosed();
        }

        onDoubleClicked: mouse => {
            if (mouse.button === Qt.LeftButton && root.windowData && !root.dragged)
                root.windowClicked();
        }
    }

    Rectangle {
        visible: dragArea.containsMouse && !root.Drag.active && root.windowData
        anchors.bottom: parent.top
        anchors.bottomMargin: 8
        anchors.horizontalCenter: parent.horizontalCenter
        width: tooltipText.implicitWidth + 16
        height: tooltipText.implicitHeight + 8
        color: Colors.inverseSurface
        radius: Styling.radius(0) / 2
        opacity: 0.9
        z: 1000

        Text {
            id: tooltipText
            anchors.centerIn: parent
            text: `${root.windowData?.title || ""}\n[${root.windowData?.class || ""}]${root.windowData?.xwayland ? " [XWayland]" : ""}`
            font.family: Config.theme.font
            font.pixelSize: 10
            color: Colors.inverseOnSurface
            horizontalAlignment: Text.AlignHCenter
        }
    }
}
