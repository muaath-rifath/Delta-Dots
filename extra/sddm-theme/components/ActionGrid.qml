import QtQuick 2.15
import QtQuick.Controls 2.15

FocusScope {
    id: root

    property var actions: []
    property int buttonSize: 48
    property int iconSize: 22
    property int spacing: 8
    property int currentIndex: 0 // At least one option highlighted by default
    property color primaryColor: "#8cd5b4"
    property color surfaceColor: "#0f1512"
    property color surfaceBrightColor: "#353b37"
    property color textColor: "#dee4de"
    property color errorColor: "#ffb4ab"
    property color errorContainerColor: "#93000a"
    property string iconFont: "Phosphor"

    signal actionTriggered(var action)
    signal escapePressed()

    implicitWidth: container.width
    implicitHeight: root.buttonSize

    // Keyboard navigation
    Keys.onLeftPressed: {
        root.currentIndex = (root.currentIndex - 1 + root.actions.length) % root.actions.length;
    }
    Keys.onRightPressed: {
        root.currentIndex = (root.currentIndex + 1) % root.actions.length;
    }
    Keys.onReturnPressed: {
        if (root.currentIndex >= 0 && root.currentIndex < root.actions.length) {
            root.actionTriggered(root.actions[root.currentIndex]);
        }
    }
    Keys.onEnterPressed: {
        if (root.currentIndex >= 0 && root.currentIndex < root.actions.length) {
            root.actionTriggered(root.actions[root.currentIndex]);
        }
    }
    Keys.onSpacePressed: {
        if (root.currentIndex >= 0 && root.currentIndex < root.actions.length) {
            root.actionTriggered(root.actions[root.currentIndex]);
        }
    }
    Keys.onEscapePressed: {
        root.escapePressed();
    }

    // Elastic Highlight from Ambxst ActionGrid.qml (lines 98-188)
    Rectangle {
        id: highlight
        z: 0
        visible: root.currentIndex >= 0 && root.currentIndex < root.actions.length
        radius: 14
        color: (root.currentIndex === root.actions.length - 1) ? root.errorContainerColor : root.primaryColor
        border.color: (root.currentIndex === root.actions.length - 1) ? root.errorColor : "transparent"
        border.width: (root.currentIndex === root.actions.length - 1) ? 1 : 0

        property Item targetItem: (root.currentIndex >= 0 && root.currentIndex < repeater.count) ? repeater.itemAt(root.currentIndex) : null

        property real tx: targetItem ? targetItem.x : 0
        property real ty: targetItem ? targetItem.y : 0
        property real tw: targetItem ? targetItem.width : 0
        property real th: targetItem ? targetItem.height : 0

        // Tracker 1 (Fast / Lead) - Ambxst ActionGrid.qml lines 113-146
        property real t1x: tx
        property real t1y: ty
        property real t1w: tw
        property real t1h: th

        Behavior on t1x { NumberAnimation { duration: 90; easing.type: Easing.OutSine } }
        Behavior on t1y { NumberAnimation { duration: 90; easing.type: Easing.OutSine } }
        Behavior on t1w { NumberAnimation { duration: 90; easing.type: Easing.OutSine } }
        Behavior on t1h { NumberAnimation { duration: 90; easing.type: Easing.OutSine } }

        // Tracker 2 (Slow / Follow) - Ambxst ActionGrid.qml lines 148-181
        property real t2x: tx
        property real t2y: ty
        property real t2w: tw
        property real t2h: th

        Behavior on t2x { NumberAnimation { duration: 240; easing.type: Easing.OutSine } }
        Behavior on t2y { NumberAnimation { duration: 240; easing.type: Easing.OutSine } }
        Behavior on t2w { NumberAnimation { duration: 240; easing.type: Easing.OutSine } }
        Behavior on t2h { NumberAnimation { duration: 240; easing.type: Easing.OutSine } }

        // Final elastic jelly geometry - Ambxst ActionGrid.qml lines 183-188
        x: Math.min(t1x, t2x) + container.x
        y: Math.min(t1y, t2y) + container.y
        width: Math.max(t1x + t1w, t2x + t2w) - Math.min(t1x, t2x)
        height: Math.max(t1y + t1h, t2y + t2h) - Math.min(t1y, t2y)

        Behavior on color { ColorAnimation { duration: 150 } }
    }

    Row {
        id: container
        anchors.centerIn: parent
        spacing: root.spacing

        Repeater {
            id: repeater
            model: root.actions

            delegate: Item {
                id: btnItem
                width: root.buttonSize
                height: root.buttonSize
                z: 1

                property bool isHovered: mouseArea.containsMouse
                property bool isActive: root.currentIndex === index
                property bool isLast: index === root.actions.length - 1

                Rectangle {
                    anchors.fill: parent
                    radius: 14
                    color: btnItem.isHovered && !btnItem.isActive ? root.surfaceBrightColor : "transparent"
                    Behavior on color { ColorAnimation { duration: 120 } }
                }

                Text {
                    anchors.centerIn: parent
                    text: modelData.icon || ""
                    font.family: root.iconFont
                    font.pixelSize: root.iconSize
                    color: btnItem.isActive ? 
                           (btnItem.isLast ? root.errorColor : root.surfaceColor) : 
                           (btnItem.isLast ? (btnItem.isHovered ? root.errorColor : root.textColor) : root.textColor)

                    Behavior on color { ColorAnimation { duration: 150 } }
                }

                MouseArea {
                    id: mouseArea
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onEntered: root.currentIndex = index
                    onClicked: root.actionTriggered(modelData)
                }
            }
        }
    }
}
