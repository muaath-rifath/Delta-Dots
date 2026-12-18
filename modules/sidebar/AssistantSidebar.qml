import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.modules.theme
import qs.config
import qs.modules.components
import qs.modules.services
import qs.modules.globals

Item {
    id: root
    anchors.fill: parent

    required property var targetScreen

    readonly property bool active: GlobalStates.assistantVisible && targetScreen.name === GlobalStates.assistantScreenName
    property alias hitbox: sidebarContainer
    property alias hasActiveFocus: inputBar.inputActiveFocus

    readonly property bool frameEnabled: (Config.bar?.frameEnabled ?? false)
    readonly property bool frameWrapped: frameEnabled && GlobalStates.assistantPinned
    readonly property int sidebarMargin: frameWrapped ? 0 : 4
    property bool wantsFocus: false
    property bool isHistoryView: false

    function focusSearchInput() {
        inputBar.focusInput();
    }

    Keys.onEscapePressed: event => {
        if (root.active) {
            event.accepted = true;
            GlobalStates.hideAssistant();
        }
    }

    Shortcut {
        sequence: "Escape"
        context: Qt.WindowShortcut
        enabled: root.active
        onActivated: GlobalStates.hideAssistant()
    }

    Connections {
        target: GlobalStates
        function onAssistantFocusRequested(wasAlreadyOpen) {
            if (targetScreen.name === GlobalStates.assistantScreenName) {
                Qt.callLater(() => {
                    if (wasAlreadyOpen) {
                        if (root.active && root.wantsFocus && inputBar.inputActiveFocus) {
                            GlobalStates.hideAssistant();
                        } else {
                            root.wantsFocus = true;
                            focusSearchInput();
                        }
                    } else {
                        root.wantsFocus = true;
                        focusSearchInput();
                    }
                });
            }
        }
    }

    onActiveChanged: {
        if (active) {
            root.wantsFocus = true;
            Qt.callLater(() => {
                focusSearchInput();
            });
        } else {
            root.wantsFocus = false;
        }
    }

    MouseArea {
        anchors.fill: parent
        propagateComposedEvents: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onPressed: mouse => {
            if (!root.wantsFocus)
                root.wantsFocus = true;
            mouse.accepted = false;
        }
    }

    // Left edge drag handle to resize sidebar
    MouseArea {
        id: resizeHandle
        width: 8
        height: sidebarContainer.height
        y: sidebarContainer.y
        visible: sidebarContainer.visible && root.active
        cursorShape: Qt.SplitHCursor
        preventStealing: true

        x: {
            if (GlobalStates.assistantPosition === "left")
                return sidebarContainer.x + sidebarContainer.width;
            return sidebarContainer.x - width;
        }

        property real pressMouseX: 0
        property int pressWidth: 0

        onPressed: {
            let mapped = mapToItem(root, mouseX, 0);
            pressMouseX = mapped.x;
            pressWidth = GlobalStates.assistantWidth;
        }

        onMouseXChanged: {
            if (!pressed)
                return;
            let mapped = mapToItem(root, mouseX, 0);
            let delta;
            if (GlobalStates.assistantPosition === "right")
                delta = pressMouseX - mapped.x;
            else
                delta = mapped.x - pressMouseX;
            GlobalStates.assistantWidth = Math.max(340, Math.min(900, pressWidth + delta));
        }

        onReleased: {
            Config.ai.sidebarWidth = GlobalStates.assistantWidth;
        }
    }

    Item {
        id: sidebarContainer
        width: Math.max(340, GlobalStates.assistantWidth) + root.sidebarMargin
        height: parent.height

        x: {
            if (GlobalStates.assistantPosition === "left")
                return root.active ? 0 : -(width);
            return root.active ? parent.width - width : parent.width;
        }

        visible: root.active || slideAnimation.running

        Behavior on x {
            NumberAnimation {
                id: slideAnimation
                duration: Config.animDuration
                easing.type: Easing.OutCubic
            }
        }

        // Main Ambxst Window Frame (variant: "bg")
        StyledRect {
            anchors.fill: parent
            anchors.topMargin: root.sidebarMargin
            anchors.bottomMargin: root.sidebarMargin
            anchors.leftMargin: GlobalStates.assistantPosition === "left" ? root.sidebarMargin : 0
            anchors.rightMargin: GlobalStates.assistantPosition === "right" ? root.sidebarMargin : 0
            variant: root.frameWrapped ? "transparent" : "bg"
            radius: root.frameWrapped ? 0 : Styling.radius(0)

            ColumnLayout {
                anchors.fill: parent
                spacing: 0

                // 1. TOP HEADER & SESSION TABS (48px)
                OpenCodeTabsBar {
                    id: tabsBar
                    Layout.fillWidth: true
                    isHistoryView: root.isHistoryView

                    onNewSessionRequested: {
                        root.isHistoryView = false;
                        OpenCodeService.createSession();
                    }

                    onHistoryRequested: {
                        root.isHistoryView = !root.isHistoryView;
                        if (root.isHistoryView) OpenCodeService.fetchSessions();
                    }

                    onCloseRequested: {
                        GlobalStates.hideAssistant();
                    }

                    onTabSelected: (index, sessionId) => {
                        root.isHistoryView = false;
                        OpenCodeService.selectSession(sessionId);
                    }

                    onTabClosed: (index, sessionId) => {
                        // Closing a tab must never delete the underlying session.
                        OpenCodeService.closeTab(sessionId);
                    }
                }

                // 2. WORKSPACE CONTEXT STRIP (36px, no folder icon per user requirement)
                OpenCodeWorkspaceBar {
                    Layout.fillWidth: true
                    visible: !root.isHistoryView
                }

                // Subtle separator under header
                Rectangle {
                    Layout.fillWidth: true
                    height: 1
                    color: Colors.outlineVariant
                    opacity: 0.3
                }

                // 3. MAIN CONVERSATION / SESSIONS VIEWPORT
                Item {
                    Layout.fillWidth: true
                    Layout.fillHeight: true

                    // Conversation Timeline (OpenCode developer workflow)
                    OpenCodeChatTimeline {
                        id: chatTimeline
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: inputBar.top
                        anchors.bottomMargin: 12
                        visible: !root.isHistoryView
                    }

                    // Sessions Manager / History View
                    OpenCodeSessionsView {
                        id: sessionsView
                        anchors.fill: parent
                        visible: root.isHistoryView

                        onSessionSelected: (sessionId, title) => {
                            root.isHistoryView = false;
                            OpenCodeService.selectSession(sessionId, title);
                        }

                        onSessionDeleted: (sessionId) => {
                            OpenCodeService.deleteSession(sessionId);
                        }
                    }

                    // 4. FLOATING BOTTOM INPUT BAR
                    OpenCodeInputBar {
                        id: inputBar
                        visible: !root.isHistoryView
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.bottom: parent.bottom
                        anchors.leftMargin: 16
                        anchors.rightMargin: 16
                        anchors.bottomMargin: 16


                    }
                }
            }
        }
    }
}
