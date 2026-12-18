pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import Quickshell.Wayland
import Quickshell.Io
import qs.modules.globals
import qs.modules.theme
import qs.modules.components
import qs.modules.bar.workspaces
import qs.modules.services
import qs.config

// GNOME Activities style overview.
// Integrated into UnifiedShellPanel: no separate popup surface.
// The current workspace's wallpaper + windows shrink toward the center while
// the dark backdrop grows inward, with workspace miniviews on top.
Item {
    id: overviewRoot

    visible: opened || progress > 0

    property var currentScreen: null
    property bool opened: false

    readonly property var monitor: {
        const monList = AxctlService.monitors.values || [];
        if (currentScreen) {
            const screenName = currentScreen.name || currentScreen;
            const found = monList.find(m => m.name === screenName);
            if (found) return found;
        }
        return AxctlService.focusedMonitor;
    }
    readonly property int monitorId: monitor?.id ?? -1
    readonly property var monitors: CompositorData.monitors
    readonly property var monitorData: monitors.find(m => m.id === monitorId) ?? null
    readonly property bool isRotated: monitorData ? (monitorData.transform % 2 === 1) : false
    readonly property real monitorScale: monitorData?.scale || 1.0

    // Monitor size in the same logical pixel space used by window previews.
    readonly property real monitorWidth: Math.max(1, Math.round((isRotated ? (monitor?.height || 1920) : (monitor?.width || 1920)) / monitorScale))
    readonly property real monitorHeight: Math.max(1, Math.round((isRotated ? (monitor?.width || 1080) : (monitor?.height || 1080)) / monitorScale))
    readonly property real monitorOffsetX: monitorData?.x || 0
    readonly property real monitorOffsetY: monitorData?.y || 0

    // Trigger counter to force re-evaluation of windows and workspaces
    property int _refreshCounter: 0
    function refreshWindows() {
        _refreshCounter++;
    }

    Connections {
        target: CompositorData
        function onWindowListChanged() { overviewRoot.refreshWindows(); }
        function onWorkspaceWindowsMapChanged() { overviewRoot.refreshWindows(); }
        function onWorkspaceOccupationMapChanged() { overviewRoot.refreshWindows(); }
    }

    Connections {
        target: AxctlService.clients
        function onValuesChanged() { overviewRoot.refreshWindows(); }
    }

    readonly property var windowList: {
        const _ = _refreshCounter;
        return (CompositorData.windowList && CompositorData.windowList.length > 0)
            ? CompositorData.windowList
            : (AxctlService.clients.values || []);
    }

    // User-selected workspace in the overview (takes precedence for instant switching)
    property int currentWorkspaceId: -1

    readonly property int activeWorkspaceId: {
        if (currentWorkspaceId > 0)
            return currentWorkspaceId;
        if (monitor && monitor.activeWorkspace && monitor.activeWorkspace.id > 0)
            return monitor.activeWorkspace.id;
        if (AxctlService.focusedWorkspace && AxctlService.focusedWorkspace.id > 0)
            return AxctlService.focusedWorkspace.id;
        if (AxctlService.focusedClient && AxctlService.focusedClient.workspace && AxctlService.focusedClient.workspace.id > 0)
            return AxctlService.focusedClient.workspace.id;
        return 1;
    }

    function getBaseWorkspaceIds() {
        const _ = _refreshCounter;
        const _opened = opened;
        const active = activeWorkspaceId;
        const shown = Math.max(1, Config.workspaces.shown || 1);
        let ids = [];

        if (Config.workspaces.dynamic) {
            const occupied = CompositorData.workspaceOccupationMap || {};
            for (const key in occupied) {
                const id = parseInt(key);
                if (id > 0 && occupied[key])
                    ids.push(id);
            }
            if (ids.indexOf(active) === -1)
                ids.push(active);
            ids.sort((a, b) => a - b);

            // In dynamic mode, always display one additional empty workspace at the end
            const maxId = ids.length > 0 ? Math.max(...ids) : active;
            ids.push(maxId + 1);
        } else {
            const group = Math.floor((active - 1) / shown);
            for (let i = 0; i < shown; i++)
                ids.push(group * shown + i + 1);
        }

        return ids;
    }

    // Workspaces shown in the top strip: occupied + current (dynamic) or the current group
    readonly property var workspaceIds: getBaseWorkspaceIds()

    property int draggingWorkspaceId: -1
    property int draggingWorkspaceSlot: -1
    property int hoverTargetSlot: -1

    Process {
        id: migrationProcess
        onExited: exitCode => {
            overviewRoot.finishMigration();
        }
    }

    Timer {
        id: migrationSafetyTimer
        interval: 600
        repeat: false
        onTriggered: {
            overviewRoot.finishMigration();
        }
    }

    function finishMigration() {
        migrationSafetyTimer.stop();
        if (!thumbnailRepeater)
            return;
        for (let i = 0; i < thumbnailRepeater.count; i++) {
            const item = thumbnailRepeater.itemAt(i);
            if (item) {
                item.cachedWindows = null;
                item.animEnabled = true;
            }
        }
    }

    function updateWorkspaceDrag(fromWsId, globalCursorX) {
        if (!fromWsId || !stripRow)
            return;

        draggingWorkspaceId = fromWsId;
        if (draggingWorkspaceSlot === -1)
            draggingWorkspaceSlot = workspaceIds.indexOf(fromWsId);

        const rowGlobalX = stripRow.mapToItem(overviewRoot, 0, 0).x;
        const relativeX = globalCursorX - rowGlobalX;
        const slotWidth = thumbWidth + stripGap;
        const targetSlot = Math.max(0, Math.min(workspaceIds.length - 1, Math.round((relativeX - thumbWidth / 2) / slotWidth)));
        hoverTargetSlot = targetSlot;
    }

    function reorderWorkspace(fromWsId, toSlotIndex) {
        if (!fromWsId || fromWsId <= 0 || !thumbnailRepeater)
            return;

        const currentIds = workspaceIds.slice();
        const fromIdx = currentIds.indexOf(fromWsId);
        if (fromIdx === -1)
            return;

        const maxSlot = currentIds.length - 1;
        const targetSlot = Math.max(0, Math.min(maxSlot, toSlotIndex));
        if (fromIdx === targetSlot)
            return;

        // Build the reordered workspace array
        let reorderedIds = currentIds.slice();
        reorderedIds.splice(fromIdx, 1);
        reorderedIds.splice(targetSlot, 0, fromWsId);

        // Map which windows were on each workspace before the move
        const map = CompositorData.workspaceWindowsMap || {};
        let originalSlotWins = [];
        for (let i = 0; i < currentIds.length; i++) {
            const wsId = currentIds[i];
            const wins = (map[wsId] || []).filter(w => w && w.monitor === monitorId);
            originalSlotWins.push(wins);
        }

        // Reordered windows matching the new workspace order
        let reorderedWins = originalSlotWins.slice();
        reorderedWins.splice(fromIdx, 1);
        reorderedWins.splice(targetSlot, 0, originalSlotWins[fromIdx]);

        // Freeze thumbnail visuals instantly so zero flicker occurs during Hyprland window migration
        for (let i = 0; i < thumbnailRepeater.count; i++) {
            const item = thumbnailRepeater.itemAt(i);
            if (item) {
                item.animEnabled = false;
                if (i < reorderedWins.length) {
                    item.cachedWindows = reorderedWins[i];
                }
            }
        }

        Qt.callLater(() => {
            for (let i = 0; i < thumbnailRepeater.count; i++) {
                const item = thumbnailRepeater.itemAt(i);
                if (item) item.animEnabled = true;
            }
        });

        // Calculate Hyprland window moves:
        // Windows currently on oldWsId must move to newWsId (where oldWsId = reorderedIds[i], newWsId = currentIds[i])
        const oldActiveWs = activeWorkspaceId;
        let newActiveWs = oldActiveWs;
        let moveOps = [];

        for (let i = 0; i < currentIds.length; i++) {
            const oldWsId = reorderedIds[i];
            const newWsId = currentIds[i];
            if (oldWsId !== newWsId) {
                if (oldActiveWs === oldWsId)
                    newActiveWs = newWsId;

                const wins = (map[oldWsId] || []).filter(w => w && w.address);
                if (wins.length > 0) {
                    moveOps.push({ oldWsId: oldWsId, newWsId: newWsId, wins: wins });
                }
            }
        }

        if (moveOps.length > 0) {
            let cmdParts = [];
            // Phase 1: move windows to unique temp workspaces (99000 + oldWsId)
            for (let i = 0; i < moveOps.length; i++) {
                const op = moveOps[i];
                const tempWs = 99000 + op.oldWsId;
                for (let j = 0; j < op.wins.length; j++) {
                    cmdParts.push(`axctl window move-to-workspace-silent ${tempWs} ${op.wins[j].address}`);
                }
            }
            // Phase 2: move from temp workspaces to target workspace IDs
            for (let i = 0; i < moveOps.length; i++) {
                const op = moveOps[i];
                for (let j = 0; j < op.wins.length; j++) {
                    cmdParts.push(`axctl window move-to-workspace-silent ${op.newWsId} ${op.wins[j].address}`);
                }
            }
            // Phase 3: switch active workspace to follow moved active workspace
            if (newActiveWs > 0) {
                currentWorkspaceId = newActiveWs;
                cmdParts.push(`axctl workspace switch ${newActiveWs}`);
            }

            const fullCmd = cmdParts.join("; ");
            migrationSafetyTimer.restart();
            migrationProcess.command = ["sh", "-c", fullCmd];
            migrationProcess.running = true;
        } else {
            finishMigration();
        }
    }

    function finishWorkspaceDrag(fromWsId, globalCursorX) {
        if (!fromWsId || !stripRow) {
            hoverTargetSlot = -1;
            draggingWorkspaceId = -1;
            draggingWorkspaceSlot = -1;
            return;
        }

        const rowGlobalX = stripRow.mapToItem(overviewRoot, 0, 0).x;
        const relativeX = globalCursorX - rowGlobalX;
        const slotWidth = thumbWidth + stripGap;
        const targetSlot = Math.max(0, Math.min(workspaceIds.length - 1, Math.round((relativeX - thumbWidth / 2) / slotWidth)));

        reorderWorkspace(fromWsId, targetSlot);

        hoverTargetSlot = -1;
        draggingWorkspaceId = -1;
        draggingWorkspaceSlot = -1;
    }

    readonly property var activeWindows: {
        const _ = _refreshCounter;
        const _opened = opened;
        const monId = monitorId;
        const wsId = activeWorkspaceId;
        const list = windowList || [];
        return list.filter(win => {
            if (!win || !win.workspace)
                return false;
            if (win.workspace.id !== wsId)
                return false;
            if (monId >= 0 && win.monitor != null) {
                const wMon = (typeof win.monitor === 'object') ? (win.monitor.id ?? -1) : win.monitor;
                if (wMon !== monId)
                    return false;
            }
            return true;
        });
    }

    // ════════════════════════════════════════════════════════════════
    // LAYOUT
    // ════════════════════════════════════════════════════════════════
    readonly property real stripSideMargin: 40
    readonly property real stripGap: 10
    readonly property real stripY: 28
    readonly property int thumbnailRadius: 6

    readonly property real thumbWidth: {
        const count = Math.max(1, workspaceIds.length + (Config.workspaces.dynamic ? 0 : 1));
        const available = Math.max(200, width - stripSideMargin * 2);
        const raw = (available - (count - 1) * stripGap) / count;
        return Math.max(70, Math.min(160, raw));
    }
    readonly property real thumbHeight: Math.max(40, Math.round(thumbWidth * monitorHeight / monitorWidth))
    readonly property real stripBottom: stripY + thumbHeight

    readonly property real mainAreaTop: stripBottom + 22
    readonly property real mainAreaBottom: Math.max(mainAreaTop + 120, height - 36)
    readonly property real mainAreaHeight: mainAreaBottom - mainAreaTop

    readonly property real mainScale: {
        const availWidth = Math.max(160, width - 128);
        const fit = Math.min(availWidth / monitorWidth, mainAreaHeight / monitorHeight);
        return Math.max(0.08, Math.min(1.0, fit));
    }
    readonly property real mainX: (width - monitorWidth * mainScale) / 2
    readonly property real mainY: mainAreaTop + (mainAreaHeight - monitorHeight * mainScale) / 2

    // Workspace currently hovered while dragging a window preview.
    property int draggingTargetWorkspace: -1

    // 0 = desktop filling the whole screen, 1 = shrunk overview state.
    property real progress: 0

    Behavior on progress {
        enabled: Config.animDuration > 0
        NumberAnimation {
            duration: Config.animDuration
            easing.type: Easing.OutCubic
        }
    }

    function initWorkspace() {
        const ws = (monitor && monitor.activeWorkspace && monitor.activeWorkspace.id > 0)
            ? monitor.activeWorkspace.id
            : (AxctlService.focusedWorkspace && AxctlService.focusedWorkspace.id > 0)
                ? AxctlService.focusedWorkspace.id
                : (AxctlService.focusedClient && AxctlService.focusedClient.workspace && AxctlService.focusedClient.workspace.id > 0)
                    ? AxctlService.focusedClient.workspace.id
                    : 1;
        currentWorkspaceId = ws;
    }

    Component.onCompleted: {
        if (opened) {
            initWorkspace();
            Qt.callLater(() => progress = 1);
        }
        forceActiveFocus();
    }

    onOpenedChanged: {
        progress = opened ? 1 : 0;
        if (opened) {
            initWorkspace();
            swipeAccumulator = 0;
            verticalAccumulator = 0;
            refreshWindows();
        } else {
            currentWorkspaceId = -1;
        }
    }

    // Sync overview if Hyprland switches workspace externally (e.g. 3-finger horizontal swipe in Hyprland)
    Connections {
        target: AxctlService
        function onFocusedWorkspaceChanged() {
            if (overviewRoot.opened && AxctlService.focusedWorkspace && AxctlService.focusedWorkspace.id > 0) {
                overviewRoot.currentWorkspaceId = AxctlService.focusedWorkspace.id;
            }
        }
    }

    // ════════════════════════════════════════════════════════════════
    // TOUCHPAD / MOUSE SWIPE & SCROLL
    // ════════════════════════════════════════════════════════════════
    property real swipeAccumulator: 0
    Timer {
        id: swipeResetTimer
        interval: 300
        onTriggered: overviewRoot.swipeAccumulator = 0
    }

    WheelHandler {
        target: null
        acceptedDevices: PointerDevice.TouchPad | PointerDevice.Mouse
        orientation: Qt.Horizontal
        onWheel: event => {
            const dx = event.angleDelta.x !== 0 ? event.angleDelta.x : event.pixelDelta.x;
            if (Math.abs(dx) > 8) {
                overviewRoot.swipeAccumulator += dx;
                swipeResetTimer.restart();
                // Natural scrolling: swipe fingers right (dx > 0) -> go left (prev workspace)
                // swipe fingers left (dx < 0) -> go right (next workspace)
                if (overviewRoot.swipeAccumulator <= -100) {
                    overviewRoot.swipeAccumulator = 0;
                    overviewRoot.stepWorkspace(1, false);
                } else if (overviewRoot.swipeAccumulator >= 100) {
                    overviewRoot.swipeAccumulator = 0;
                    overviewRoot.stepWorkspace(-1, false);
                }
            }
        }
    }

    property real verticalAccumulator: 0
    Timer {
        id: verticalResetTimer
        interval: 300
        onTriggered: overviewRoot.verticalAccumulator = 0
    }

    WheelHandler {
        target: null
        acceptedDevices: PointerDevice.Mouse
        orientation: Qt.Vertical
        onWheel: event => {
            const dy = event.angleDelta.y;
            if (Math.abs(dy) > 10) {
                overviewRoot.verticalAccumulator += dy;
                verticalResetTimer.restart();
                if (overviewRoot.verticalAccumulator <= -120) {
                    overviewRoot.verticalAccumulator = 0;
                    overviewRoot.stepWorkspace(1, false);
                } else if (overviewRoot.verticalAccumulator >= 120) {
                    overviewRoot.verticalAccumulator = 0;
                    overviewRoot.stepWorkspace(-1, false);
                }
            }
        }
    }

    focus: true

    // ════════════════════════════════════════════════════════════════
    // BACKDROP (full-screen dimmed wallpaper, GNOME Activities style)
    // ════════════════════════════════════════════════════════════════
    Item {
        id: backdrop
        anchors.fill: parent
        opacity: overviewRoot.opened ? 1 : 0

        Behavior on opacity {
            enabled: Config.animDuration > 0
            NumberAnimation {
                duration: Config.animDuration
                easing.type: Easing.OutCubic
            }
        }

        // Dark background base
        Rectangle {
            anchors.fill: parent
            color: Colors.background
        }

        // Fullscreen wallpaper
        TintedWallpaper {
            id: overviewWallpaper
            anchors.fill: parent
            tintEnabled: GlobalStates.wallpaperManager ? GlobalStates.wallpaperManager.tintEnabled : false

            property string lockscreenFramePath: {
                if (!GlobalStates.wallpaperManager)
                    return "";
                return GlobalStates.wallpaperManager.getLockscreenFramePath(GlobalStates.wallpaperManager.currentWallpaper);
            }

            source: lockscreenFramePath ? "file://" + lockscreenFramePath : ""
        }

        // Dim overlay so wallpaper is darkened behind overview
        Rectangle {
            anchors.fill: parent
            color: Colors.scrim
            opacity: 0.65
        }

        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: overviewRoot.closeOverview()
        }
    }

    // ════════════════════════════════════════════════════════════════
    // APPLICATION WINDOWS (scale down directly on overview backdrop)
    // ════════════════════════════════════════════════════════════════
    Item {
        id: workspaceLayer
        z: 1

        width: overviewRoot.monitorWidth
        height: overviewRoot.monitorHeight
        x: overviewRoot.mainX * overviewRoot.progress
        y: overviewRoot.mainY * overviewRoot.progress
        scale: 1 + (overviewRoot.mainScale - 1) * overviewRoot.progress
        transformOrigin: Item.TopLeft

        Repeater {
            model: overviewRoot.activeWindows

            delegate: OverviewWindow {
                id: previewWindow
                required property var modelData

                overview: overviewRoot
                windowData: modelData
                monitorData: overviewRoot.monitorData
                scale: 1
                xOffset: 0
                yOffset: 0
                availableWidth: overviewRoot.monitorWidth
                availableHeight: overviewRoot.monitorHeight
                active: overviewRoot.opened

                onWindowClicked: overviewRoot.activateWindow(windowData)
                onWindowClosed: {
                    if (windowData)
                        AxctlService.dispatch(`closewindow address:${windowData.address}`);
                }
            }
        }
    }

    // ════════════════════════════════════════════════════════════════
    // WORKSPACE STRIP (miniviews)
    // ════════════════════════════════════════════════════════════════
    Item {
        id: strip
        z: 2

        width: overviewRoot.width
        height: overviewRoot.thumbHeight
        y: overviewRoot.stripY - (1 - Math.min(1, overviewRoot.progress)) * 28
        opacity: Math.max(0, Math.min(1, (overviewRoot.progress - 0.1) / 0.65))

        Row {
            id: stripRow
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: overviewRoot.stripGap

            Repeater {
                id: thumbnailRepeater
                model: overviewRoot.workspaceIds

                delegate: WorkspaceThumbnail {
                    required property int modelData
                    required property int index

                    overviewRootItem: overviewRoot
                    workspaceId: modelData
                    workspaceSlotIndex: index
                    isActive: modelData === overviewRoot.activeWorkspaceId
                    monitorId: overviewRoot.monitorId
                    monitorWidth: overviewRoot.monitorWidth
                    monitorHeight: overviewRoot.monitorHeight
                    monitorOffsetX: overviewRoot.monitorOffsetX
                    monitorOffsetY: overviewRoot.monitorOffsetY
                    thumbWidth: overviewRoot.thumbWidth
                    thumbHeight: overviewRoot.thumbHeight

                    onWorkspaceClicked: overviewRoot.switchWorkspace(workspaceId)
                    onWorkspaceDoubleClicked: {
                        overviewRoot.switchWorkspace(workspaceId);
                        overviewRoot.closeOverview();
                    }
                    onWorkspaceClosed: wsId => overviewRoot.removeWorkspace(wsId)
                }
            }

            // Fixed mode: "+" preview tile to add a workspace
            ClippingRectangle {
                id: addWorkspaceTile
                visible: !Config.workspaces.dynamic
                width: overviewRoot.thumbWidth
                height: overviewRoot.thumbHeight
                radius: overviewRoot.thumbnailRadius
                antialiasing: true
                color: addMouseArea.containsMouse ? Colors.surfaceContainerHighest : Colors.surfaceContainerLow
                border.width: (addMouseArea.containsMouse || isDragTarget) ? 2 : 1
                border.color: (addMouseArea.containsMouse || isDragTarget) ? Styling.srItem("overprimary") : Qt.rgba(Colors.outline.r, Colors.outline.g, Colors.outline.b, 0.45)
                opacity: 0.85

                property bool isDragTarget: false
                readonly property int nextWsId: {
                    const ids = overviewRoot.workspaceIds;
                    return (ids && ids.length > 0 ? Math.max(...ids) : 1) + 1;
                }

                Text {
                    anchors.centerIn: parent
                    text: "+"
                    font.family: Config.theme.font
                    font.pixelSize: Math.max(18, Math.round(parent.height * 0.35))
                    font.bold: true
                    color: (addMouseArea.containsMouse || addWorkspaceTile.isDragTarget) ? Styling.srItem("overprimary") : Colors.outline
                }

                MouseArea {
                    id: addMouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        const targetId = addWorkspaceTile.nextWsId;
                        Config.workspaces.shown = Math.max(1, (Config.workspaces.shown || 1) + 1);
                        overviewRoot.switchWorkspace(targetId);
                    }
                }

                DropArea {
                    anchors.fill: parent
                    onEntered: {
                        addWorkspaceTile.isDragTarget = true;
                        overviewRoot.draggingTargetWorkspace = addWorkspaceTile.nextWsId;
                    }
                    onExited: {
                        addWorkspaceTile.isDragTarget = false;
                        if (overviewRoot.draggingTargetWorkspace === addWorkspaceTile.nextWsId)
                            overviewRoot.draggingTargetWorkspace = -1;
                    }
                }
            }
        }
    }

    // ════════════════════════════════════════════════════════════════
    // ACTIONS
    // ════════════════════════════════════════════════════════════════
    function closeOverview() {
        Visibilities.setActiveModule("");
    }

    function activateWindow(win) {
        if (!win)
            return;

        Visibilities.setActiveModule("");
        Qt.callLater(() => {
            AxctlService.dispatch(`focuswindow address:${win.address}`);
        });
    }

    function removeWorkspace(wsId) {
        if (!wsId || wsId <= 0)
            return;

        const ids = workspaceIds;
        if (!ids || ids.length <= 1)
            return;

        let fallback = -1;
        const remaining = ids.filter(id => id !== wsId);
        if (remaining.length > 0) {
            let closest = remaining[0];
            let minDiff = Math.abs(closest - wsId);
            for (let i = 1; i < remaining.length; i++) {
                const diff = Math.abs(remaining[i] - wsId);
                if (diff < minDiff) {
                    minDiff = diff;
                    closest = remaining[i];
                }
            }
            fallback = closest;
        }

        if (CompositorData.customWorkspaceOrder && CompositorData.customWorkspaceOrder.length > 0) {
            CompositorData.customWorkspaceOrder = CompositorData.customWorkspaceOrder.filter(id => id !== wsId);
        }

        if (Config.workspaces.dynamic) {
            if (activeWorkspaceId === wsId && fallback > 0) {
                switchWorkspace(fallback);
            } else if (currentWorkspaceId === wsId) {
                currentWorkspaceId = fallback > 0 ? fallback : (AxctlService.focusedWorkspace?.id || 1);
            }
        } else {
            if (activeWorkspaceId === wsId && fallback > 0) {
                switchWorkspace(fallback);
            }
            Config.workspaces.shown = Math.max(1, (Config.workspaces.shown || 1) - 1);
        }
    }

    function switchWorkspace(workspaceId) {
        if (workspaceId > 0) {
            currentWorkspaceId = workspaceId;
            AxctlService.dispatch(`workspace ${workspaceId}`);
        }
    }

    function stepWorkspace(delta, wrap) {
        const ids = workspaceIds;
        if (!ids || ids.length === 0)
            return;

        let index = ids.indexOf(activeWorkspaceId);
        if (index === -1)
            index = 0;

        let targetIndex;
        if (wrap) {
            targetIndex = (index + delta + ids.length) % ids.length;
        } else {
            targetIndex = Math.max(0, Math.min(ids.length - 1, index + delta));
        }

        if (targetIndex !== index) {
            switchWorkspace(ids[targetIndex]);
        }
    }

    Keys.onPressed: event => {
        if (event.key === Qt.Key_Escape) {
            closeOverview();
            event.accepted = true;
        } else if (event.key === Qt.Key_Left) {
            stepWorkspace(-1, false);
            event.accepted = true;
        } else if (event.key === Qt.Key_Right) {
            stepWorkspace(1, false);
            event.accepted = true;
        } else if (event.key === Qt.Key_Backtab || (event.key === Qt.Key_Tab && (event.modifiers & Qt.ShiftModifier))) {
            stepWorkspace(-1, true);
            event.accepted = true;
        } else if (event.key === Qt.Key_Tab) {
            stepWorkspace(1, true);
            event.accepted = true;
        }
    }
}
