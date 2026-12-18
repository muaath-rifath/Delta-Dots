pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.modules.theme
import qs.modules.components
import qs.config

StyledRect {
    id: root

    property var tabs: []
    property string currentTab: ""
    signal tabSelected(string tabId)

    variant: "common"
    Layout.fillWidth: true
    implicitHeight: 38
    radius: Styling.radius(-2)

    Flickable {
        id: flickable
        anchors.fill: parent
        anchors.margins: 3
        contentWidth: tabsRow.implicitWidth
        contentHeight: height
        clip: true
        boundsBehavior: Flickable.StopAtBounds

        WheelHandler {
            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
            onWheel: event => {
                flickable.contentX = Math.max(0, Math.min(flickable.contentWidth - flickable.width, flickable.contentX - event.angleDelta.y));
            }
        }

        RowLayout {
            id: tabsRow
            spacing: 4
            height: parent.height

            Repeater {
                model: root.tabs

                delegate: Button {
                    id: subtabBtn
                    required property var modelData
                    Layout.fillHeight: true
                    implicitWidth: subtabLabel.implicitWidth + 24
                    flat: true
                    hoverEnabled: true

                    readonly property bool isSelected: root.currentTab === modelData.id

                    background: StyledRect {
                        variant: subtabBtn.isSelected ? "primary" : (subtabBtn.hovered ? "focus" : "common")
                        radius: Styling.radius(-4)

                        Behavior on color {
                            enabled: Config.animDuration > 0
                            ColorAnimation {
                                duration: Config.animDuration / 2
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    contentItem: Text {
                        id: subtabLabel
                        text: subtabBtn.modelData.label
                        font.family: Config.theme.font
                        font.pixelSize: Styling.fontSize(-1)
                        font.weight: subtabBtn.isSelected ? Font.Bold : Font.Normal
                        color: subtabBtn.isSelected ? Styling.srItem("primary") : Colors.overBackground
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter

                        Behavior on color {
                            enabled: Config.animDuration > 0
                            ColorAnimation {
                                duration: Config.animDuration / 2
                                easing.type: Easing.OutCubic
                            }
                        }
                    }

                    onClicked: {
                        root.currentTab = modelData.id;
                        root.tabSelected(modelData.id);
                    }
                }
            }
        }
    }
}
