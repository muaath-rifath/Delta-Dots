pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Widgets
import Quickshell.Wayland
import qs.modules.globals
import qs.modules.theme
import qs.modules.components
import qs.modules.services
import qs.modules.bar.workspaces
import qs.config

// Small workspace miniview shown in the top strip of the overview.
Item {
    id: root

    property var overviewRootItem: null
    required property int workspaceId
    required property int workspaceSlotIndex
    required property bool isActive
    required property int monitorId
    required property real monitorWidth
    required property real monitorHeight
    required property real monitorOffsetX
    required property real monitorOffsetY
    required property real thumbWidth
    required property real thumbHeight

    property bool hovered: false
    property bool isDragTarget: false

    // Workspace rearrange drag state
    property bool isDraggingSelf: false
    property real dragOffsetX: 0
    property bool animEnabled: true

    // Cached windows during workspace migration to guarantee zero flicker
    property var cachedWindows: null

    readonly property real slotDistance: root.thumbWidth + (root.overviewRootItem ? root.overviewRootItem.stripGap : 10)

    // Bouncy sideways displacement when another workspace is dragged past this slot
    readonly property real computedSlideOffset: {
        if (root.isDraggingSelf || !root.overviewRootItem)
            return 0;

        const draggingId = root.overviewRootItem.draggingWorkspaceId;
        const targetSlot = root.overviewRootItem.hoverTargetSlot;
        const fromSlot = root.overviewRootItem.draggingWorkspaceSlot;

        if (draggingId <= 0 || targetSlot === -1 || fromSlot === -1 || targetSlot === fromSlot)
            return 0;

        const mySlot = root.workspaceSlotIndex;
        if (fromSlot < targetSlot) {
            // Dragged to the right: items between fromSlot + 1 and targetSlot bounce left
            if (mySlot > fromSlot && mySlot <= targetSlot)
                return -slotDistance;
        } else if (fromSlot > targetSlot) {
            // Dragged to the left: items between targetSlot and fromSlot - 1 bounce right
            if (mySlot >= targetSlot && mySlot < fromSlot)
                return slotDistance;
        }
        return 0;
    }

    readonly property bool isDropTargetSlot: root.overviewRootItem && root.overviewRootItem.hoverTargetSlot === root.workspaceSlotIndex && root.overviewRootItem.draggingWorkspaceId !== root.workspaceId && root.overviewRootItem.draggingWorkspaceId > 0

    signal workspaceClicked
    signal workspaceDoubleClicked
    signal workspaceClosed(int workspaceId)

    // Subtle, clean corner radius (6px) instead of overly-rounded pills
    readonly property int thumbRadius: 6

    readonly property bool overviewOpened: root.overviewRootItem ? root.overviewRootItem.opened : false

    readonly property real previewScale: monitorWidth > 0 ? thumbWidth / monitorWidth : 0
    readonly property var windows: {
        if (cachedWindows !== null)
            return cachedWindows;
        const _opened = overviewOpened;
        const map = CompositorData.workspaceWindowsMap || {};
        const list = map[workspaceId] || [];
        return list.filter(win => win && win.monitor === monitorId);
    }

    width: thumbWidth
    height: thumbHeight
    z: root.isDraggingSelf ? 1000 : 1

    // Floating visual tile container (moves with mouse or bounces sideways to give space)
    Item {
        id: tileContainer
        width: parent.width
        height: parent.height
        x: root.isDraggingSelf ? root.dragOffsetX : root.computedSlideOffset
        y: root.isDraggingSelf ? -4 : 0
        z: root.isDraggingSelf ? 100 : 1
        scale: root.isDraggingSelf ? 1.08 : 1.0

        Behavior on x {
            enabled: root.animEnabled && !root.isDraggingSelf && (Config.animDuration > 0)
            NumberAnimation {
                duration: 280
                easing.type: Easing.OutBack
                easing.overshoot: 1.3
            }
        }

        Behavior on y {
            enabled: Config.animDuration > 0
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutBack
                easing.overshoot: 1.2
            }
        }

        Behavior on scale {
            enabled: Config.animDuration > 0
            NumberAnimation {
                duration: 180
                easing.type: Easing.OutBack
                easing.overshoot: 1.2
            }
        }

        // Lift elevation glow when dragging
        Rectangle {
            anchors.fill: parent
            anchors.margins: -3
            radius: root.thumbRadius + 3
            color: "transparent"
            border.width: 2
            border.color: Styling.srItem("overprimary")
            opacity: root.isDraggingSelf ? 0.75 : 0
            visible: opacity > 0
            Behavior on opacity {
                NumberAnimation { duration: 150 }
            }
        }

        // Tile container: ClippingRectangle strictly clips all contents (wallpaper, windows)
        // to the thumbnail's rounded corners so windows never bleed or overflow.
        ClippingRectangle {
            id: tile
            anchors.fill: parent
            radius: root.thumbRadius
            color: root.isActive ? Colors.surfaceContainerHigh : Colors.surfaceContainer
            antialiasing: true
            border.width: (root.isActive || root.hovered || root.isDragTarget || root.isDraggingSelf) ? 2 : 1
            border.color: (root.isActive || root.isDraggingSelf) ? Styling.srItem("overprimary") : (root.isDragTarget ? Colors.tertiary : (root.hovered ? Colors.outline : Qt.rgba(Colors.outline.r, Colors.outline.g, Colors.outline.b, 0.4)))

            Image {
                id: wallpaper
                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize: Qt.size(Math.round(root.thumbWidth), Math.round(root.thumbHeight))
                opacity: 0.55

                property string lockscreenFramePath: {
                    if (!GlobalStates.wallpaperManager)
                        return "";
                    return GlobalStates.wallpaperManager.getLockscreenFramePath(GlobalStates.wallpaperManager.currentWallpaper);
                }

                source: lockscreenFramePath ? "file://" + lockscreenFramePath : ""
            }

            // Live mini window views
            Repeater {
                model: root.windows

                delegate: Item {
                    id: miniWin
                    required property var modelData

                    readonly property real scaleFactor: root.previewScale
                    readonly property real winX: ((modelData.at?.[0] || 0) - root.monitorOffsetX) * scaleFactor
                    readonly property real winY: ((modelData.at?.[1] || 0) - root.monitorOffsetY) * scaleFactor
                    readonly property real winW: Math.max(4, Math.round((modelData.size?.[0] || 0) * scaleFactor))
                    readonly property real winH: Math.max(4, Math.round((modelData.size?.[1] || 0) * scaleFactor))

                    x: Math.round(winX)
                    y: Math.round(winY)
                    width: winW
                    height: winH

                    property var toplevel: null

                    Timer {
                        id: miniRetryTimer
                        interval: 100
                        repeat: false
                        onTriggered: {
                            if (root.overviewOpened && !miniWin.toplevel) {
                                miniWin.updateToplevel();
                            }
                        }
                    }

                    function updateToplevel() {
                        if (!root.overviewOpened) {
                            toplevel = null;
                            return;
                        }
                        const toplevels = ToplevelManager.toplevels.values || [];
                        const cls = (modelData.class || modelData.initialClass || "").toLowerCase();
                        if (!cls) {
                            toplevel = null;
                            return;
                        }
                        const candidates = toplevels.filter(t => {
                            if (!t) return false;
                            const appId = (t.appId || "").toLowerCase();
                            return appId === cls || appId.includes(cls) || cls.includes(appId);
                        });
                        if (candidates.length === 0) {
                            toplevel = null;
                            if (root.overviewOpened) miniRetryTimer.restart();
                            return;
                        }
                        if (candidates.length === 1) {
                            toplevel = candidates[0];
                            return;
                        }
                        toplevel = candidates.find(t => t && t.title === (modelData.title || "")) || candidates[0];
                    }

                    Connections {
                        target: ToplevelManager.toplevels
                        function onObjectInsertedPost() { miniWin.updateToplevel(); }
                        function onObjectRemovedPost() { miniWin.updateToplevel(); }
                    }

                    Connections {
                        target: root
                        function onOverviewOpenedChanged() {
                            miniWin.updateToplevel();
                            if (root.overviewOpened && !miniWin.toplevel) {
                                miniRetryTimer.restart();
                            }
                        }
                    }

                    onModelDataChanged: updateToplevel()
                    Component.onCompleted: updateToplevel()
                    readonly property string iconPath: AppSearch.guessIcon(modelData.class || "")
                    readonly property real iconSize: Math.max(6, Math.min(22, Math.min(winW, winH) * 0.55))

                    ClippingRectangle {
                        anchors.fill: parent
                        radius: Math.min(3, root.thumbRadius - 2)
                        antialiasing: true
                        color: Qt.rgba(Colors.background.r, Colors.background.g, Colors.background.b, 0.45)
                        border.width: 1
                        border.color: Qt.rgba(Colors.outline.r, Colors.outline.g, Colors.outline.b, 0.5)

                        ScreencopyView {
                            id: miniPreview
                            anchors.fill: parent
                            captureSource: (Config.performance.windowPreview && root.overviewRootItem && root.overviewRootItem.opened) ? miniWin.toplevel : null
                            live: root.overviewRootItem ? root.overviewRootItem.opened : false
                            visible: Config.performance.windowPreview
                        }

                        Image {
                            anchors.centerIn: parent
                            width: miniWin.iconSize
                            height: miniWin.iconSize
                            source: Quickshell.iconPath(miniWin.iconPath, "image-missing")
                            sourceSize: Qt.size(miniWin.iconSize, miniWin.iconSize)
                            asynchronous: true
                            visible: !Config.performance.windowPreview || !miniPreview.hasContent
                            opacity: 0.9
                        }
                    }
                }
            }

            // Hover tint
            Rectangle {
                anchors.fill: parent
                color: root.hovered ? Qt.rgba(Colors.surface.r, Colors.surface.g, Colors.surface.b, 0.18) : "transparent"
            }
        }

        // Workspace number badge
        Rectangle {
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            anchors.margins: 5
            width: label.implicitWidth + 10
            height: label.implicitHeight + 2
            radius: height / 2
            color: root.isActive ? Styling.srItem("overprimary") : Qt.rgba(Colors.background.r, Colors.background.g, Colors.background.b, 0.7)
            z: 10

            Text {
                id: label
                anchors.centerIn: parent
                text: root.workspaceId
                font.family: Config.theme.font
                font.pixelSize: Math.max(9, Math.min(12, Config.theme.fontSize - 4))
                color: root.isActive ? Colors.overPrimary : Colors.overSurface
            }
        }

        // GNOME style close button for empty workspaces
        Rectangle {
            id: closeButton
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 4
            width: 18
            height: 18
            radius: 9
            color: closeMouseArea.containsMouse ? (Colors.error || "#ff5555") : Qt.rgba(Colors.surfaceContainerHighest.r, Colors.surfaceContainerHighest.g, Colors.surfaceContainerHighest.b, 0.85)
            visible: (root.hovered || closeMouseArea.containsMouse) && root.windows.length === 0 && (root.overviewRootItem ? root.overviewRootItem.workspaceIds.length > 1 : false)
            opacity: visible ? 1 : 0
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
                font.pixelSize: 10
                font.bold: true
            }

            MouseArea {
                id: closeMouseArea
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: mouse => {
                    mouse.accepted = true;
                    root.workspaceClosed(root.workspaceId);
                }
            }
        }
    }

    MouseArea {
        id: mainMouseArea
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton

        property real startScreenX: 0
        property bool dragStarted: false

        onEntered: root.hovered = true
        onExited: {
            if (!pressed)
                root.hovered = false;
        }

        onPressed: mouse => {
            startScreenX = mouse.x;
            dragStarted = false;
            root.dragOffsetX = 0;
            root.isDraggingSelf = false;
        }

        onPositionChanged: mouse => {
            if (!pressed)
                return;

            const delta = mouse.x - startScreenX;
            if (!dragStarted && Math.abs(delta) > 6) {
                dragStarted = true;
                root.isDraggingSelf = true;
                if (root.overviewRootItem) {
                    root.overviewRootItem.draggingWorkspaceId = root.workspaceId;
                    root.overviewRootItem.draggingWorkspaceSlot = root.workspaceSlotIndex;
                }
            }

            if (dragStarted) {
                root.dragOffsetX = delta;
                if (root.overviewRootItem) {
                    const globalX = mapToItem(root.overviewRootItem, mouse.x, 0).x;
                    root.overviewRootItem.updateWorkspaceDrag(root.workspaceId, globalX);
                }
            }
        }

        onReleased: mouse => {
            if (dragStarted) {
                const globalX = mapToItem(root.overviewRootItem, mouse.x, 0).x;
                if (root.overviewRootItem) {
                    root.overviewRootItem.finishWorkspaceDrag(root.workspaceId, globalX);
                }
                root.isDraggingSelf = false;
                root.dragOffsetX = 0;
                dragStarted = false;
                root.hovered = false;
            } else {
                root.isDraggingSelf = false;
                root.dragOffsetX = 0;
                dragStarted = false;
                root.workspaceClicked();
            }
        }

        onCanceled: {
            root.isDraggingSelf = false;
            root.dragOffsetX = 0;
            dragStarted = false;
        }

        onDoubleClicked: {
            if (!dragStarted)
                root.workspaceDoubleClicked();
        }
    }

    DropArea {
        anchors.fill: parent

        onEntered: {
            if (!root.overviewRootItem || root.isDraggingSelf)
                return;
            root.isDragTarget = true;
            root.overviewRootItem.draggingTargetWorkspace = root.workspaceId;
        }
        onExited: {
            root.isDragTarget = false;
            if (root.overviewRootItem && root.overviewRootItem.draggingTargetWorkspace === root.workspaceId)
                root.overviewRootItem.draggingTargetWorkspace = -1;
        }
    }
}
