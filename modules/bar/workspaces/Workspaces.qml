pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import Quickshell.Widgets
import qs.modules.theme
import qs.modules.components
import qs.modules.services
import qs.modules.globals
import qs.config

Item {
    id: workspacesWidget
    required property var bar
    required property string orientation
    readonly property var monitor: AxctlService.monitorFor(bar.screen)
    readonly property Toplevel activeWindow: ToplevelManager.activeToplevel

    readonly property int activeWorkspaceId: (monitor && monitor.activeWorkspace ? monitor.activeWorkspace.id : undefined) || 1
    readonly property int workspaceGroup: Math.floor((activeWorkspaceId - 1) / Config.workspaces.shown)
    property var visibleWorkspaces: []
    property int widgetPadding: 4
    property real radius: Styling.radius(0)
    property real startRadius: radius
    property real endRadius: radius

    property int baseSize: 36
    property int pillHeight: 28
    property int appButtonSize: 24

    function getWindowsForWorkspace(wsId) {
        if (CompositorData.workspaceWindowsMap && CompositorData.workspaceWindowsMap[wsId]) {
            return CompositorData.workspaceWindowsMap[wsId];
        }
        const clients = AxctlService.clients.values || [];
        return clients.filter(c => c && c.workspace && c.workspace.id === wsId && !c.hidden);
    }

    function updateVisibleWorkspaces() {
        const activeId = activeWorkspaceId;
        const clients = AxctlService.clients.values || [];

        if (Config.workspaces.dynamic) {
            const occupiedSet = new Set();
            for (let i = 0; i < clients.length; i++) {
                const c = clients[i];
                if (c && c.workspace && c.workspace.id > 0 && !c.hidden) {
                    occupiedSet.add(c.workspace.id);
                }
            }
            if (CompositorData.workspaceOccupationMap) {
                for (const idStr in CompositorData.workspaceOccupationMap) {
                    if (CompositorData.workspaceOccupationMap[idStr]) {
                        occupiedSet.add(parseInt(idStr));
                    }
                }
            }
            occupiedSet.add(activeId);
            visibleWorkspaces = Array.from(occupiedSet).sort((a, b) => a - b).slice(0, Config.workspaces.shown);
        } else {
            const groupStart = workspaceGroup * Config.workspaces.shown + 1;
            const count = Config.workspaces.shown;
            const list = [];
            for (let i = 0; i < count; i++) {
                list.push(groupStart + i);
            }
            visibleWorkspaces = list;
        }
    }

    Timer {
        id: updateTimer
        interval: 60
        repeat: false
        onTriggered: workspacesWidget.updateVisibleWorkspaces()
    }

    property string currentActiveAddress: ""

    Socket {
        id: hyprSocket
        path: `${Quickshell.env("XDG_RUNTIME_DIR") || "/run/user/1000"}/hypr/${Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE")}/.socket2.sock`
        connected: (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || "").length > 0
        parser: SplitParser {
            splitMarker: "\n"
            onRead: data => {
                const line = data.trim();
                if (line.startsWith("activewindowv2>>")) {
                    const rawAddr = line.substring(16).trim();
                    if (rawAddr.length > 0) {
                        workspacesWidget.currentActiveAddress = "0x" + rawAddr;
                    } else {
                        workspacesWidget.currentActiveAddress = "";
                    }
                } else if (line.startsWith("openwindow>>") || line.startsWith("closewindow>>") || line.startsWith("movewindowv2>>")) {
                    updateTimer.restart();
                }
            }
        }
    }

    Component.onCompleted: {
        const client = AxctlService.focusedClient;
        if (client && client.address) {
            workspacesWidget.currentActiveAddress = client.address;
        }
        updateTimer.restart();
    }

    Connections {
        target: AxctlService
        function onActiveWindowAddressChanged() {
            if (workspacesWidget.currentActiveAddress === "" && AxctlService.activeWindowAddress) {
                workspacesWidget.currentActiveAddress = AxctlService.activeWindowAddress;
            }
        }
    }

    Connections {
        target: AxctlService.workspaces
        function onValuesChanged() {
            updateTimer.restart();
        }
    }

    Connections {
        target: CompositorData
        function onWindowListChanged() {
            updateTimer.restart();
        }
    }

    onActiveWorkspaceIdChanged: {
        updateTimer.restart();
    }

    readonly property bool effectiveContainBar: Config.bar.containBar && ((Config.bar.frameEnabled !== undefined ? Config.bar.frameEnabled : false))

    implicitWidth: orientation === "vertical" ? baseSize : (mainRow.implicitWidth + widgetPadding * 2)
    implicitHeight: orientation === "vertical" ? (mainColumn.implicitHeight + widgetPadding * 2) : baseSize

    // Main single container enclosing all workspaces
    StyledRect {
        id: bgRect
        variant: "bg"
        anchors.fill: parent
        enableShadow: Config.showBackground && (!effectiveContainBar || Config.bar.keepBarShadow)

        topLeftRadius: orientation === "vertical" ? workspacesWidget.startRadius : workspacesWidget.startRadius
        topRightRadius: orientation === "vertical" ? workspacesWidget.startRadius : workspacesWidget.endRadius
        bottomLeftRadius: orientation === "vertical" ? workspacesWidget.endRadius : workspacesWidget.startRadius
        bottomRightRadius: orientation === "vertical" ? workspacesWidget.endRadius : workspacesWidget.endRadius
    }

    WheelHandler {
        onWheel: event => {
            if (event.angleDelta.y < 0)
                AxctlService.dispatch(`workspace r+1`);
            else if (event.angleDelta.y > 0)
                AxctlService.dispatch(`workspace r-1`);
        }
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.BackButton
        onPressed: event => {
            if (event.button === Qt.BackButton) {
                AxctlService.dispatch(`togglespecialworkspace`);
            }
        }
    }

    // ─────────────────────────────────────────
    // HORIZONTAL ORIENTATION
    // ─────────────────────────────────────────
    RowLayout {
        id: mainRow
        visible: workspacesWidget.orientation === "horizontal"
        anchors.centerIn: parent
        spacing: 4

        Repeater {
            model: workspacesWidget.visibleWorkspaces

            delegate: Item {
                id: wsDelegateH
                required property int modelData
                required property int index

                readonly property int wsId: modelData
                readonly property bool isActiveWs: wsId === workspacesWidget.activeWorkspaceId
                readonly property var wsWindows: workspacesWidget.getWindowsForWorkspace(wsId)
                readonly property bool hasWindows: wsWindows.length > 0

                implicitHeight: workspacesWidget.pillHeight
                implicitWidth: hasWindows ? (wsGroupPillH.implicitWidth) : (isActiveWs ? 26 : 14)
                Layout.alignment: Qt.AlignVCenter

                // Separated gray container per workspace grouping only its own apps
                StyledRect {
                    id: wsGroupPillH
                    visible: wsDelegateH.hasWindows
                    anchors.fill: parent
                    variant: "focus"
                    radius: Styling.radius(-4)
                    enableShadow: false

                    implicitWidth: appRowH.implicitWidth + 4
                    implicitHeight: workspacesWidget.pillHeight

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: AxctlService.dispatch(`workspace ${wsDelegateH.wsId}`)
                    }

                    RowLayout {
                        id: appRowH
                        anchors.centerIn: parent
                        spacing: 2

                        Repeater {
                            model: wsDelegateH.wsWindows

                            delegate: Item {
                                id: appItemH
                                required property var modelData
                                required property int index

                                readonly property bool isFocused: {
                                    const activeAddr = workspacesWidget.currentActiveAddress || AxctlService.activeWindowAddress;
                                    if (activeAddr && activeAddr.length > 0) {
                                        return modelData.address === activeAddr;
                                    }
                                    return false;
                                }

                                width: workspacesWidget.appButtonSize
                                height: workspacesWidget.appButtonSize

                                // Active app highlight only - strictly for the active window
                                StyledRect {
                                    id: appHighlightH
                                    anchors.fill: parent
                                    anchors.margins: 1
                                    variant: "primary"
                                    radius: Styling.radius(-6)
                                    visible: appItemH.isFocused
                                }

                                IconImage {
                                    id: appIconH
                                    anchors.centerIn: parent
                                    width: Math.round(workspacesWidget.appButtonSize * 0.70)
                                    height: width
                                    opacity: appItemH.isFocused ? 1.0 : (appMouseH.containsMouse ? 1.0 : 0.75)
                                    source: {
                                        const desktopEntry = DesktopEntries.heuristicLookup(modelData.class);
                                        if (desktopEntry && desktopEntry.icon) {
                                            return Quickshell.iconPath(desktopEntry.icon, "application-x-executable");
                                        }
                                        return Quickshell.iconPath(AppSearch.getCachedIcon(modelData.class), "application-x-executable");
                                    }
                                    smooth: true
                                }

                                Tinted {
                                    sourceItem: appIconH
                                    anchors.fill: appIconH
                                }

                                MouseArea {
                                    id: appMouseH
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        AxctlService.dispatch("focuswindow address:" + modelData.address);
                                    }
                                }

                                StyledToolTip {
                                    show: appMouseH.containsMouse
                                    tooltipText: modelData.title || modelData.class
                                }
                            }
                        }
                    }
                }

                // Active empty workspace pill
                StyledRect {
                    visible: !wsDelegateH.hasWindows && wsDelegateH.isActiveWs
                    anchors.fill: parent
                    variant: "focus"
                    radius: Styling.radius(-4)
                    enableShadow: false

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: AxctlService.dispatch(`workspace ${wsDelegateH.wsId}`)
                    }

                    Text {
                        anchors.centerIn: parent
                        text: `${wsDelegateH.wsId}`
                        font.family: Config.theme.font
                        font.pixelSize: 12
                        font.bold: true
                        color: Styling.srItem("primary")
                    }
                }

                // Inactive empty workspace dot
                Item {
                    visible: !wsDelegateH.hasWindows && !wsDelegateH.isActiveWs
                    anchors.fill: parent

                    Rectangle {
                        anchors.centerIn: parent
                        width: 6
                        height: 6
                        radius: 3
                        color: Colors.overBackground
                        opacity: 0.35
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: AxctlService.dispatch(`workspace ${wsDelegateH.wsId}`)
                    }
                }
            }
        }
    }

    // ─────────────────────────────────────────
    // VERTICAL ORIENTATION
    // ─────────────────────────────────────────
    ColumnLayout {
        id: mainColumn
        visible: workspacesWidget.orientation === "vertical"
        anchors.centerIn: parent
        spacing: 4

        Repeater {
            model: workspacesWidget.visibleWorkspaces

            delegate: Item {
                id: wsDelegateV
                required property int modelData
                required property int index

                readonly property int wsId: modelData
                readonly property bool isActiveWs: wsId === workspacesWidget.activeWorkspaceId
                readonly property var wsWindows: workspacesWidget.getWindowsForWorkspace(wsId)
                readonly property bool hasWindows: wsWindows.length > 0

                implicitWidth: workspacesWidget.pillHeight
                implicitHeight: hasWindows ? (wsGroupPillV.implicitHeight) : (isActiveWs ? 26 : 14)
                Layout.alignment: Qt.AlignHCenter

                // Separated gray container per workspace grouping only its own apps
                StyledRect {
                    id: wsGroupPillV
                    visible: wsDelegateV.hasWindows
                    anchors.fill: parent
                    variant: "focus"
                    radius: Styling.radius(-4)
                    enableShadow: false

                    implicitHeight: appColV.implicitHeight + 4
                    implicitWidth: workspacesWidget.pillHeight

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: AxctlService.dispatch(`workspace ${wsDelegateV.wsId}`)
                    }

                    ColumnLayout {
                        id: appColV
                        anchors.centerIn: parent
                        spacing: 2

                        Repeater {
                            model: wsDelegateV.wsWindows

                            delegate: Item {
                                id: appItemV
                                required property var modelData
                                required property int index

                                readonly property bool isFocused: {
                                    const activeAddr = workspacesWidget.currentActiveAddress || AxctlService.activeWindowAddress;
                                    if (activeAddr && activeAddr.length > 0) {
                                        return modelData.address === activeAddr;
                                    }
                                    return false;
                                }

                                width: workspacesWidget.appButtonSize
                                height: workspacesWidget.appButtonSize

                                // Active app highlight only - strictly for the active window
                                StyledRect {
                                    id: appHighlightV
                                    anchors.fill: parent
                                    anchors.margins: 1
                                    variant: "primary"
                                    radius: Styling.radius(-6)
                                    visible: appItemV.isFocused
                                }

                                IconImage {
                                    id: appIconV
                                    anchors.centerIn: parent
                                    width: Math.round(workspacesWidget.appButtonSize * 0.70)
                                    height: width
                                    opacity: appItemV.isFocused ? 1.0 : (appMouseV.containsMouse ? 1.0 : 0.75)
                                    source: {
                                        const desktopEntry = DesktopEntries.heuristicLookup(modelData.class);
                                        if (desktopEntry && desktopEntry.icon) {
                                            return Quickshell.iconPath(desktopEntry.icon, "application-x-executable");
                                        }
                                        return Quickshell.iconPath(AppSearch.getCachedIcon(modelData.class), "application-x-executable");
                                    }
                                    smooth: true
                                }

                                Tinted {
                                    sourceItem: appIconV
                                    anchors.fill: appIconV
                                }

                                MouseArea {
                                    id: appMouseV
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        AxctlService.dispatch("focuswindow address:" + modelData.address);
                                    }
                                }

                                StyledToolTip {
                                    show: appMouseV.containsMouse
                                    tooltipText: modelData.title || modelData.class
                                }
                            }
                        }
                    }
                }

                // Active empty workspace pill
                StyledRect {
                    visible: !wsDelegateV.hasWindows && wsDelegateV.isActiveWs
                    anchors.fill: parent
                    variant: "focus"
                    radius: Styling.radius(-4)
                    enableShadow: false

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: AxctlService.dispatch(`workspace ${wsDelegateV.wsId}`)
                    }

                    Text {
                        anchors.centerIn: parent
                        text: `${wsDelegateV.wsId}`
                        font.family: Config.theme.font
                        font.pixelSize: 12
                        font.bold: true
                        color: Styling.srItem("primary")
                    }
                }

                // Inactive empty workspace dot
                Item {
                    visible: !wsDelegateV.hasWindows && !wsDelegateV.isActiveWs
                    anchors.fill: parent

                    Rectangle {
                        anchors.centerIn: parent
                        width: 6
                        height: 6
                        radius: 3
                        color: Colors.overBackground
                        opacity: 0.35
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: AxctlService.dispatch(`workspace ${wsDelegateV.wsId}`)
                    }
                }
            }
        }
    }
}
