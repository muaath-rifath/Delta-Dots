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
    implicitHeight: 48

    signal newSessionRequested()
    signal historyRequested()
    signal closeRequested()
    signal tabSelected(int index, string sessionId)
    signal tabClosed(int index, string sessionId)

    property var sessionList: OpenCodeService.openTabs
    property int selectedIndex: 0
    property bool isHistoryView: false

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 12
        anchors.rightMargin: 12
        spacing: 8

        // Scrollable Session Tabs Viewport
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true

            Flickable {
                id: tabFlickable
                anchors.fill: parent
                contentWidth: tabRow.width
                contentHeight: parent.height
                flickableDirection: Flickable.HorizontalFlick
                boundsBehavior: Flickable.StopAtBounds

                Row {
                    id: tabRow
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3

                    Repeater {
                        model: root.sessionList.length

                        delegate: Rectangle {
                            id: tabPill
                            property int tabIndex: index
                            property var sessionData: (root.sessionList && root.sessionList.length > index) ? root.sessionList[index] : null
                            property string sessionTitle: sessionData ? (sessionData.title || ("Session #" + (index + 1))) : "Untitled Session"
                            property string sessionId: sessionData ? sessionData.id : ("local_" + index)
                            property bool isSelected: !root.isHistoryView && sessionId === OpenCodeService.currentSessionId

                            height: 34
                            width: Math.min(180, tabLabel.implicitWidth) + 42
                            color: isSelected ? Colors.primary : (tabHover.hovered ? Colors.surfaceBright : Colors.surface)
                            border.width: 1
                            border.color: isSelected ? Colors.primary : Colors.outlineVariant

                            // Dynamic Corner Morphing (16px outer, 8px inner adjacent)
                            topLeftRadius: {
                                if (index === 0) return Styling.radius(0);
                                return isSelected ? (Styling.radius(0) / 2) : Styling.radius(0);
                            }
                            bottomLeftRadius: {
                                if (index === 0) return Styling.radius(0);
                                return isSelected ? (Styling.radius(0) / 2) : Styling.radius(0);
                            }
                            topRightRadius: {
                                if (index === (root.sessionList.length - 1)) return Styling.radius(0);
                                return isSelected ? (Styling.radius(0) / 2) : Styling.radius(0);
                            }
                            bottomRightRadius: {
                                if (index === (root.sessionList.length - 1)) return Styling.radius(0);
                                return isSelected ? (Styling.radius(0) / 2) : Styling.radius(0);
                            }

                            Behavior on topLeftRadius { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                            Behavior on topRightRadius { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                            Behavior on bottomLeftRadius { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                            Behavior on bottomRightRadius { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 150 } }

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 11
                                anchors.rightMargin: 6
                                spacing: 4

                                Text {
                                    id: tabLabel
                                    text: tabPill.sessionTitle
                                    font.family: Config.theme.font
                                    font.pixelSize: Styling.fontSize(-2)
                                    font.weight: tabPill.isSelected ? Font.Bold : Font.Medium
                                    color: tabPill.isSelected ? Colors.overPrimary : (tabHover.hovered ? Colors.overSurface : Colors.overSurfaceVariant)
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                    Layout.minimumWidth: 0
                                }

                                Item {
                                    width: 16
                                    height: 16
                                    z: 2

                                    Text {
                                        anchors.centerIn: parent
                                        text: "×"
                                        font.pixelSize: 14
                                        font.weight: Font.Bold
                                        color: tabPill.isSelected ? Colors.overPrimary : Colors.outline
                                        opacity: closeHover.hovered ? 1.0 : (tabPill.isSelected ? 0.75 : 0.5)
                                    }

                                    MouseArea {
                                        id: closeHover
                                        z: 2
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: mouse => {
                                            mouse.accepted = true;
                                            root.tabClosed(tabPill.tabIndex, tabPill.sessionId);
                                        }
                                    }
                                }
                            }

                            MouseArea {
                                id: tabHover
                                z: 0
                                anchors.fill: parent
                                anchors.rightMargin: 24
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    root.selectedIndex = tabPill.tabIndex;
                                    root.tabSelected(tabPill.tabIndex, tabPill.sessionId);
                                }
                            }
                        }
                    }
                }
            }
        }

        // Dedicated + Button (Ambxst Squircle 36x36px, radius: 16px)
        Button {
            id: addBtn
            enabled: OpenCodeService.connected
            Layout.preferredWidth: 36
            Layout.preferredHeight: 36
            flat: true
            padding: 0

            contentItem: Text {
                text: Icons.plus
                font.family: Icons.font
                font.pixelSize: 16
                color: addBtn.hovered ? Colors.primary : Colors.overSurfaceVariant
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }

            background: Rectangle {
                radius: Styling.radius(0) // Exactly 16px
                color: addBtn.pressed ? Colors.primary : (addBtn.hovered ? Colors.surfaceBright : Colors.surface)
                border.width: 1
                border.color: addBtn.hovered ? Colors.primary : Colors.outlineVariant
            }

            onClicked: root.newSessionRequested()
        }

        // History / All Sessions Button (Ambxst Squircle 36x36px, radius: 16px)
        Button {
            id: histBtn
            Layout.preferredWidth: 36
            Layout.preferredHeight: 36
            flat: true
            padding: 0

            contentItem: Text {
                text: Icons.arrowCounterClockwise || Icons.clock
                font.family: Icons.font
                font.pixelSize: 16
                color: root.isHistoryView ? Colors.overPrimary : (histBtn.hovered ? Colors.primary : Colors.overSurfaceVariant)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }

            background: Rectangle {
                radius: Styling.radius(0)
                color: root.isHistoryView ? Colors.primary : (histBtn.pressed ? Colors.primary : (histBtn.hovered ? Colors.surfaceBright : Colors.surface))
                border.width: 1
                border.color: (root.isHistoryView || histBtn.hovered) ? Colors.primary : Colors.outlineVariant
            }

            onClicked: {
                root.historyRequested();
            }
        }

        // Close Assistant Button (Ambxst Squircle 36x36px, radius: 16px)
        Button {
            id: closeBtn
            Layout.preferredWidth: 36
            Layout.preferredHeight: 36
            flat: true
            padding: 0

            contentItem: Text {
                text: GlobalStates.assistantPosition === "right" ? Icons.caretRight : Icons.caretLeft
                font.family: Icons.font
                font.pixelSize: 16
                color: closeBtn.hovered ? Colors.error : Colors.overSurfaceVariant
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }

            background: Rectangle {
                radius: Styling.radius(0)
                color: closeBtn.pressed ? Colors.error : (closeBtn.hovered ? Qt.rgba(Colors.error.r, Colors.error.g, Colors.error.b, 0.15) : Colors.surface)
                border.width: 1
                border.color: closeBtn.hovered ? Colors.error : Colors.outlineVariant
            }

            onClicked: root.closeRequested()
        }
    }
}
