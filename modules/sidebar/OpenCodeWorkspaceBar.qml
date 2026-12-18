import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import qs.modules.theme
import qs.config
import qs.modules.services
import qs.modules.components

Item {
    id: root
    implicitHeight: 36
    property alias workspacePopup: workspaceMenu
    FolderDialog {
        id: folderDialog
        title: "Choose a workspace for a new OpenCode session"
        onAccepted: {
            let url = selectedFolder.toString();
            if (url.indexOf("file://") === 0) OpenCodeService.createSession(decodeURIComponent(url.slice(7)));
        }
    }
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: 14; anchors.rightMargin: 14
        spacing: 6
        Button {
            id: workspaceButton
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.preferredHeight: 28
            leftPadding: 10
            rightPadding: 10
            enabled: OpenCodeService.connected
            text: OpenCodeService.currentWorkspace || "Choose workspace"
            onClicked: workspaceMenu.open()
            StyledToolTip { tooltipText: "Choose a workspace for a new session"; show: workspaceButton.hovered && !workspaceMenu.visible }
            contentItem: RowLayout {
                spacing: 6
                Text {
                    id: workspaceLabel
                    Layout.fillWidth: true
                    text: workspaceButton.text
                    color: Colors.overSurface
                    elide: Text.ElideMiddle
                    verticalAlignment: Text.AlignVCenter
                    font.family: Config.theme.font
                    font.pixelSize: Styling.fontSize(-3)
                }
                Text {
                    visible: !!OpenCodeService.currentBranch
                    text: OpenCodeService.currentBranch
                    color: Colors.outline
                    font.family: Config.theme.font
                    font.pixelSize: Styling.fontSize(-3)
                    elide: Text.ElideMiddle
                    Layout.maximumWidth: 90
                }
                Text {
                    text: "Change"
                    color: workspaceButton.hovered ? Colors.primary : Colors.overSurfaceVariant
                    font.family: Config.theme.font
                    font.pixelSize: Styling.fontSize(-3)
                    font.weight: Font.DemiBold
                }
                Text { text: "▾"; color: workspaceButton.hovered ? Colors.primary : Colors.outline; font.pixelSize: 11 }
            }
            background: Rectangle {
                radius: Styling.radius(-4)
                color: workspaceButton.hovered ? Colors.surfaceBright : Colors.surface
                border.color: workspaceButton.hovered ? Colors.primary : Colors.outlineVariant
            }
            Popup {
                id: workspaceMenu
                x: 0
                y: workspaceButton.height + 6
                width: workspaceButton.width
                height: Math.min(360, 84 + Math.max(40, OpenCodeService.workspaces.length * 48))
                padding: 8
                closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside
                background: Rectangle {
                    radius: Styling.radius(0)
                    color: Colors.surface
                    border.color: Colors.outlineVariant
                }
                contentItem: ColumnLayout {
                    spacing: 6
                    Button {
                        id: chooseButton
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        padding: 0
                        onClicked: { workspaceMenu.close(); folderDialog.open(); }
                        contentItem: RowLayout {
                            spacing: 10
                            Text {
                                text: "+"
                                font.pixelSize: 19
                                font.weight: Font.Medium
                                color: chooseButton.hovered ? Colors.overPrimary : Colors.primary
                            }
                            Text {
                                Layout.fillWidth: true
                                text: "Choose another folder…"
                                font.family: Config.theme.font
                                font.pixelSize: Styling.fontSize(-2)
                                font.weight: Font.DemiBold
                                color: chooseButton.hovered ? Colors.overPrimary : Colors.overSurface
                                elide: Text.ElideRight
                            }
                        }
                        leftPadding: 12
                        rightPadding: 12
                        background: Rectangle {
                            radius: Styling.radius(-4)
                            color: chooseButton.hovered ? Colors.primary : Colors.surfaceContainer
                        }
                    }
                    Text {
                        Layout.fillWidth: true
                        Layout.leftMargin: 8
                        text: "Start a session in a recent workspace"
                        color: Colors.outline
                        font.family: Config.theme.font
                        font.pixelSize: Styling.fontSize(-3)
                        elide: Text.ElideRight
                    }
                    ListView {
                        id: workspaceList
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 2
                        model: OpenCodeService.workspaces
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: OpenCodeScrollBar {}
                        delegate: ItemDelegate {
                            id: workspaceItem
                            required property string modelData
                            width: workspaceList.width - (workspaceList.contentHeight > workspaceList.height ? 12 : 0)
                            height: 46
                            padding: 0
                            leftPadding: 10; rightPadding: 10
                            highlighted: hovered
                            onClicked: {
                                workspaceMenu.close();
                                OpenCodeService.createSession(modelData);
                            }
                            contentItem: RowLayout {
                                spacing: 8
                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1
                                    Text {
                                        Layout.fillWidth: true
                                        text: workspaceItem.modelData.split("/").filter(x => x).pop() || "/"
                                        font.family: Config.theme.font
                                        font.pixelSize: Styling.fontSize(-2)
                                        font.weight: Font.DemiBold
                                        color: workspaceItem.highlighted ? Colors.overPrimary : Colors.overSurface
                                        elide: Text.ElideRight
                                    }
                                    Text {
                                        Layout.fillWidth: true
                                        text: workspaceItem.modelData
                                        font.family: Config.theme.font
                                        font.pixelSize: Styling.fontSize(-3)
                                        color: workspaceItem.highlighted ? Colors.overPrimary : Colors.outline
                                        elide: Text.ElideMiddle
                                    }
                                }
                                Text {
                                    visible: workspaceItem.modelData === OpenCodeService.currentWorkspace
                                    text: "✓"
                                    font.pixelSize: 13
                                    color: workspaceItem.highlighted ? Colors.overPrimary : Colors.primary
                                }
                            }
                            background: Rectangle {
                                radius: Styling.radius(-4)
                                color: workspaceItem.highlighted ? Colors.primary : "transparent"
                            }
                        }
                    }
                }
            }
        }
    }
}
