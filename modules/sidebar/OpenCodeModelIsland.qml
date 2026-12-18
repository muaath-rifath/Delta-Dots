import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.modules.theme
import qs.config
import qs.modules.services
import qs.modules.components

ComboBox {
    id: root
    model: OpenCodeService.favoriteModels
    textRole: "label"
    valueRole: "label"
    enabled: OpenCodeService.connected && !OpenCodeService.changingSession && !!OpenCodeService.currentSessionId
    readonly property var selectedModel: OpenCodeService.availableModels.find(m => m.label === OpenCodeService.currentModel)
    readonly property string modelName: selectedModel ? selectedModel.name : (OpenCodeService.currentModel ? OpenCodeService.currentModel.split("/").pop() : "Default model")
    implicitWidth: Math.max(100, Math.min(155, modelMetrics.advanceWidth + 36))
    implicitHeight: 36
    Layout.minimumWidth: 100
    Layout.maximumWidth: 155
    Layout.preferredWidth: implicitWidth
    Layout.fillWidth: false
    displayText: OpenCodeService.currentModel || "Default model"
    onActivated: index => OpenCodeService.setModel(model[index].label)
    StyledToolTip {
        tooltipText: root.modelName
        show: root.hovered && !root.popup.visible
    }
    TextMetrics {
        id: modelMetrics
        font.family: Config.theme.font
        font.pixelSize: Styling.fontSize(-2)
        font.weight: Font.DemiBold
        text: root.modelName
    }
    contentItem: Text {
        text: root.modelName
        color: root.enabled ? Colors.overSurface : Colors.outline
        font.family: Config.theme.font
        font.pixelSize: Styling.fontSize(-2)
        font.weight: Font.DemiBold
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
        leftPadding: 12
        rightPadding: 24
    }
    indicator: Text {
        x: root.width - width - 12
        y: (root.height - height) / 2
        text: "▾"
        color: Colors.outline
        font.pixelSize: 12
    }
    background: Rectangle {
        radius: Styling.radius(0)
        color: root.pressed ? Colors.surfaceBright : Colors.surface
        border.color: root.hovered ? Colors.primary : Colors.outlineVariant
    }
    delegate: ItemDelegate {
        required property var modelData
        required property int index
        width: ListView.view ? ListView.view.width : Math.max(0, root.popup.width - root.popup.leftPadding - root.popup.rightPadding)
        text: modelData.name + " · " + modelData.providerID
        highlighted: root.highlightedIndex === index
        contentItem: Text {
            text: parent.text
            font.family: Config.theme.font
            font.pixelSize: Styling.fontSize(-2)
            color: parent.highlighted ? Colors.overPrimary : Colors.overSurface
            elide: Text.ElideMiddle
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: Styling.radius(-4)
            color: parent.highlighted ? Colors.primary : "transparent"
        }
    }
    popup: Popup {
        x: (root.width - width) / 2
        y: -height - 6
        width: Math.max(190, Math.min(220, root.width + 50))
        height: Math.min(320, Math.max(60, listView.contentHeight + 12))
        padding: 6
        contentItem: ListView {
            id: listView
            clip: true
            implicitHeight: contentHeight
            model: root.popup.visible ? root.delegateModel : null
            currentIndex: root.highlightedIndex
            ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded }
        }
        background: Rectangle {
            color: Colors.surface
            radius: Styling.radius(0)
            border.color: Colors.outlineVariant
            Text {
                anchors.centerIn: parent
                width: parent.width - 28
                visible: OpenCodeService.favoriteModels.length === 0
                text: "No available favorites. Add models to favorites in OpenCode."
                color: Colors.overSurfaceVariant
                font.family: Config.theme.font
                font.pixelSize: Styling.fontSize(-2)
                wrapMode: Text.Wrap
                horizontalAlignment: Text.AlignHCenter
            }
        }
    }
}
