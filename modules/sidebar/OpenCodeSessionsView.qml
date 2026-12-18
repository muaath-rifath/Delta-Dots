import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.modules.theme
import qs.config
import qs.modules.components
import qs.modules.services
import qs.modules.globals

Item {
    id: root
    signal sessionSelected(string sessionId, string title)
    signal sessionDeleted(string sessionId)
    readonly property bool deleteConfirmationVisible: deleteDialog.visible
    readonly property var filteredSessions: {
        let query = search.text.trim().toLowerCase();
        if (!query) return OpenCodeService.sessions;
        return OpenCodeService.sessions.filter(s =>
            (s.title || "").toLowerCase().indexOf(query) >= 0 ||
            (s.location && s.location.directory || "").toLowerCase().indexOf(query) >= 0);
    }

    Dialog {
        id: deleteDialog
        property string sessionId: ""
        property string sessionTitle: ""
        parent: Overlay.overlay
        anchors.centerIn: parent
        width: Math.min(340, parent ? parent.width - 32 : 340)
        implicitHeight: 190
        modal: true
        title: "Delete session?"
        standardButtons: Dialog.Cancel | Dialog.Ok
        contentItem: Text {
            text: "Delete “" + deleteDialog.sessionTitle + "” and its child sessions? This cannot be undone."
            color: Colors.overSurface
            font.family: Config.theme.font
            wrapMode: Text.Wrap
        }
        onOpened: {
            let confirmButton = standardButton(Dialog.Ok);
            if (confirmButton) confirmButton.text = "Delete";
        }
        onAccepted: root.sessionDeleted(sessionId)
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 16
        anchors.rightMargin: 12
        anchors.topMargin: 16
        anchors.bottomMargin: 12
        spacing: 12

        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 3
                Text {
                    text: "Session history"
                    font.family: Config.theme.font
                    font.pixelSize: Styling.fontSize(1)
                    font.weight: Font.Bold
                    color: Colors.overBackground
                }
                Text {
                    text: OpenCodeService.sessionsLoading ? "Refreshing…" : root.filteredSessions.length + (root.filteredSessions.length === 1 ? " session" : " sessions")
                    font.family: Config.theme.font
                    font.pixelSize: Styling.fontSize(-3)
                    color: Colors.outline
                }
            }
            Button {
                id: refreshButton
                Layout.preferredWidth: 34; Layout.preferredHeight: 34
                padding: 0
                enabled: OpenCodeService.connected && !OpenCodeService.sessionsLoading
                StyledToolTip { tooltipText: "Refresh sessions"; show: refreshButton.hovered }
                onClicked: OpenCodeService.fetchSessions()
                contentItem: Text {
                    text: Icons.arrowCounterClockwise || Icons.clock
                    font.family: Icons.font; font.pixelSize: 15
                    color: refreshButton.hovered ? Colors.primary : Colors.overSurfaceVariant
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: Styling.radius(-2)
                    color: refreshButton.hovered ? Colors.surfaceBright : Colors.surface
                    border.color: Colors.outlineVariant
                }
            }
        }
        TextField {
            id: search
            objectName: "historySearch"
            Layout.fillWidth: true
            Layout.rightMargin: 4
            Layout.preferredHeight: 38
            Keys.onEscapePressed: event => { event.accepted = true; GlobalStates.hideAssistant(); }
            placeholderText: "Search titles or workspaces"
            placeholderTextColor: Colors.outline
            color: Colors.overSurface
            font.family: Config.theme.font
            font.pixelSize: Styling.fontSize(-2)
            leftPadding: 12; rightPadding: 12
            background: Rectangle {
                radius: Styling.radius(-2)
                color: Colors.surface
                border.color: search.activeFocus ? Colors.primary : Colors.outlineVariant
            }
        }
        Text {
            Layout.fillWidth: true
            visible: !!OpenCodeService.actionError || !!OpenCodeService.connectionError
            text: OpenCodeService.actionError || OpenCodeService.connectionError
            color: Colors.error
            font.family: Config.theme.font
            font.pixelSize: Styling.fontSize(-3)
            wrapMode: Text.Wrap
        }
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            ListView {
                id: sessionList
                objectName: "historyList"
                anchors.fill: parent
                clip: true
                spacing: 7
                model: root.filteredSessions
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: OpenCodeScrollBar { objectName: "historyScrollbar" }
                delegate: Item {
                    id: row
                    required property var modelData
                    width: sessionList.width - 12
                    height: 72
                    readonly property bool selected: modelData.id === OpenCodeService.currentSessionId
                    Rectangle {
                        anchors.fill: parent
                        radius: Styling.radius(-2)
                        color: row.selected ? Qt.rgba(Colors.primary.r, Colors.primary.g, Colors.primary.b, 0.10) : (openArea.containsMouse ? Colors.surfaceBright : Colors.surface)
                        border.color: row.selected ? Colors.primary : Colors.outlineVariant
                    }
                    MouseArea {
                        id: openArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.sessionSelected(row.modelData.id, row.modelData.title || "")
                    }
                    ColumnLayout {
                        anchors.left: parent.left; anchors.right: deleteButton.left
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.leftMargin: 12; anchors.rightMargin: 8
                        spacing: 4
                        Text {
                            Layout.fillWidth: true
                            text: row.modelData.title || "Untitled session"
                            color: Colors.overSurface
                            font.family: Config.theme.font
                            font.pixelSize: Styling.fontSize(-1)
                            font.weight: Font.DemiBold
                            elide: Text.ElideRight
                        }
                        RowLayout {
                            Layout.fillWidth: true
                            spacing: 6
                            Text {
                                text: OpenCodeService.activeSessions[row.modelData.id] ? "Running" : (row.modelData.outcome || "Idle")
                                color: row.selected ? Colors.primary : Colors.outline
                                font.family: Config.theme.font
                                font.pixelSize: Styling.fontSize(-3)
                            }
                            Text { text: "·"; color: Colors.outline; font.pixelSize: 10 }
                            Text {
                                Layout.fillWidth: true
                                text: row.modelData.location && row.modelData.location.directory || ""
                                color: Colors.overSurfaceVariant
                                font.family: Config.theme.font
                                font.pixelSize: Styling.fontSize(-3)
                                elide: Text.ElideMiddle
                            }
                        }
                    }
                    Button {
                        id: deleteButton
                        objectName: "deleteSessionButton"
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: 34; height: 34; padding: 0
                        StyledToolTip { tooltipText: "Delete session"; show: deleteButton.hovered }
                        onClicked: {
                            deleteDialog.sessionId = row.modelData.id;
                            deleteDialog.sessionTitle = row.modelData.title || "Untitled session";
                            deleteDialog.open();
                        }
                        contentItem: Text {
                            text: Icons.trash
                            font.family: Icons.font; font.pixelSize: 15
                            color: deleteButton.hovered ? Colors.error : Colors.outline
                            horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                        }
                        background: Rectangle {
                            radius: Styling.radius(-3)
                            color: deleteButton.hovered ? Qt.rgba(Colors.error.r, Colors.error.g, Colors.error.b, 0.12) : "transparent"
                        }
                    }
                }
            }
            Text {
                anchors.centerIn: parent
                width: parent.width - 30
                visible: !OpenCodeService.sessionsLoading && !root.filteredSessions.length
                text: search.text.trim() ? "No sessions match your search." : "No sessions yet. Start a new conversation to see it here."
                color: Colors.outline
                font.family: Config.theme.font
                font.pixelSize: Styling.fontSize(-2)
                horizontalAlignment: Text.AlignHCenter
                wrapMode: Text.Wrap
            }
        }
    }
}
