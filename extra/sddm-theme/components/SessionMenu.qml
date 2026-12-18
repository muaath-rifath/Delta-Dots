import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15

FocusScope {
    id: root

    property string font: "Roboto Condensed"
    property string iconFont: "Phosphor"
    property color surfaceColor: "#0f1512"
    property color surfaceContainerColor: "#18201b"
    property color surfaceBrightColor: "#353b37"
    property color primaryColor: "#8cd5b4"
    property color textColor: "#dee4de"
    property color textDimColor: "#8a938d"
    property color errorColor: "#ffb4ab"
    property color errorContainerColor: "#93000a"

    // 3 Notch Modes: 0: Idle, 1: Sessions, 2: Power
    property int currentMode: 0
    readonly property bool isExpanded: currentMode !== 0

    onCurrentModeChanged: {
        if (currentMode === 1) {
            Qt.callLater(() => { root.forceActiveFocus(); });
        } else if (currentMode === 2) {
            Qt.callLater(() => { powerActionGrid.forceActiveFocus(); });
        }
    }

    // Keyboard navigation in Sessions mode
    Keys.onUpPressed: {
        if (currentMode === 1) {
            root.selectedIndex = (root.selectedIndex - 1 + root.sessionCount) % root.sessionCount;
        }
    }
    Keys.onDownPressed: {
        if (currentMode === 1) {
            root.selectedIndex = (root.selectedIndex + 1) % root.sessionCount;
        }
    }
    Keys.onReturnPressed: {
        if (currentMode === 1) root.currentMode = 0;
    }
    Keys.onEnterPressed: {
        if (currentMode === 1) root.currentMode = 0;
    }
    Keys.onSpacePressed: {
        if (currentMode === 1) root.currentMode = 0;
    }
    Keys.onEscapePressed: {
        root.currentMode = 0;
    }

    property int selectedIndex: {
        if (typeof sessionModel !== "undefined" && sessionModel.lastIndex >= 0) {
            return sessionModel.lastIndex;
        }
        return 0;
    }

    function getSessionTitle(idx) {
        if (typeof sessionModel === "undefined" || sessionModel.count === 0 || idx < 0 || idx >= sessionModel.count) {
            return "Hyprland";
        }
        var mIdx = sessionModel.index(idx, 0);
        var name = sessionModel.data(mIdx, 260);
        if (!name || name === "" || name === undefined) {
            var file = sessionModel.data(mIdx, 258) || "";
            name = file.replace(/^.*[\\\/]/, '').replace(/\.desktop$/, '');
        }
        if (!name || name === "" || name === undefined) {
            name = "Session " + (idx + 1);
        }
        return name;
    }

    readonly property string currentSessionName: getSessionTitle(selectedIndex)

    // Accurate session count
    readonly property int sessionCount: (typeof sessionModel !== "undefined" && sessionModel.count > 0) ? sessionModel.count : 2

    // Measure text accurately
    TextMetrics {
        id: testMetrics
        font.family: root.font
        font.pixelSize: 13
        font.weight: Font.DemiBold
        text: root.currentSessionName
    }

    // Dynamic width per mode:
    readonly property real targetWidth: {
        if (currentMode === 1) return Math.max(testMetrics.width + 72 + (targetEar * 2), 260);
        if (currentMode === 2) return 200; // Power mode
        return Math.max(testMetrics.width + 44 + (targetEar * 2), 230); // Idle mode
    }

    // Dynamic height based on exact content
    readonly property real targetHeight: {
        if (currentMode === 1) return 10 + (sessionCount * 36) + ((sessionCount - 1) * 6) + 12;
        if (currentMode === 2) return 60;
        return 44; // Idle mode: 44px
    }

    readonly property real targetEar: 18 // 18px pronounced concave ear curve connecting to top panel
    readonly property real targetBottomRadius: isExpanded ? 14 : 18 // Curvier 18px bottom corners when idle, 14px when open

    width: targetWidth
    height: targetHeight

    // Smooth dual-axis morphing animation
    Behavior on width {
        NumberAnimation {
            duration: 300
            easing.type: root.isExpanded ? Easing.OutBack : Easing.OutQuart
            easing.overshoot: root.isExpanded ? 1.2 : 1.0
        }
    }

    Behavior on height {
        NumberAnimation {
            duration: 300
            easing.type: root.isExpanded ? Easing.OutBack : Easing.OutQuart
            easing.overshoot: root.isExpanded ? 1.2 : 1.0
        }
    }

    property real currentEar: targetEar
    Behavior on currentEar {
        NumberAnimation { duration: 250; easing.type: Easing.OutQuad }
    }

    property real currentBottomRadius: targetBottomRadius
    Behavior on currentBottomRadius {
        NumberAnimation { duration: 250; easing.type: Easing.OutQuad }
    }

    anchors.top: parent.top
    anchors.horizontalCenter: parent.horizontalCenter
    z: 200

    // Hardware-Accelerated Ambxst Liquid Drop Canvas (Notch.qml lines 498-531)
    // No drop shadow when expanded
    Canvas {
        id: notchCanvas
        anchors.fill: parent
        antialiasing: true

        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();

            var w = width;
            var h = height;
            var rc = root.currentEar;
            var rBot = root.currentBottomRadius;
            var wCenter = w - rc * 2;

            if (wCenter <= 0 || h <= 0) return;

            ctx.beginPath();
            // 1. Start top-left at (0, 0) on screen bezel
            ctx.moveTo(0, 0);

            // 2. Left concave ear: curves down from screen edge into notch wall
            ctx.arc(0, rc, rc, 3 * Math.PI / 2, 2 * Math.PI, false);

            // 3. Left vertical wall
            ctx.lineTo(rc, h - rBot);

            // 4. Bottom-left convex curve
            ctx.arcTo(rc, h, rc + rBot, h, rBot);

            // 5. Bottom horizontal floor
            ctx.lineTo(rc + wCenter - rBot, h);

            // 6. Bottom-right convex curve
            ctx.arcTo(rc + wCenter, h, rc + wCenter, h - rBot, rBot);

            // 7. Right vertical wall
            ctx.lineTo(rc + wCenter, rc);

            // 8. Right concave ear: curves up from notch wall back onto screen edge
            ctx.arc(w, rc, rc, Math.PI, 3 * Math.PI / 2, false);

            // 9. Close top edge
            ctx.lineTo(w, 0);
            ctx.lineTo(0, 0);
            ctx.closePath();

            // Fill solid droplet
            ctx.fillStyle = root.surfaceColor;
            ctx.fill();

            // Continuous perimeter outline
            ctx.strokeStyle = root.surfaceBrightColor;
            ctx.lineWidth = 1.2;
            ctx.stroke();
        }

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
    }

    // Content Layer (centered within droplet body between the concave ears)
    Item {
        anchors.fill: parent
        anchors.leftMargin: root.currentEar
        anchors.rightMargin: root.currentEar
        clip: true

        // ==========================================
        // VIEW 0: IDLE STATE (Session Name + Caret)
        // ==========================================
        Item {
            anchors.fill: parent
            visible: root.currentMode === 0
            opacity: root.currentMode === 0 ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 150 } }

            Row {
                id: headerRow
                anchors.centerIn: parent
                spacing: 8

                Text {
                    text: root.currentSessionName
                    font.family: root.font
                    font.pixelSize: 13
                    font.weight: Font.DemiBold
                    color: root.textColor
                    anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                    text: "\ue136" // Caret down
                    font.family: root.iconFont
                    font.pixelSize: 10
                    color: root.textColor
                    opacity: 0.6
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.currentMode = 1 // Open Session Switcher Mode
            }
        }

        // ==========================================
        // VIEW 1: SESSIONS MODE (Pure sessions list, no drop shadow, keyboard navigatable)
        // ==========================================
        Column {
            id: sessionCol
            anchors.fill: parent
            anchors.topMargin: 10
            anchors.bottomMargin: 12
            anchors.leftMargin: 6
            anchors.rightMargin: 6
            spacing: 6
            visible: root.currentMode === 1
            opacity: root.currentMode === 1 ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 200 } }

            Repeater {
                model: root.sessionCount

                delegate: Rectangle {
                    id: sessionItem
                    width: parent.width
                    height: 36

                    readonly property bool isSelected: root.selectedIndex === index
                    property bool isHovered: itemMouse.containsMouse

                    radius: 12
                    color: isSelected ? root.primaryColor : (isHovered ? root.surfaceBrightColor : "transparent")

                    Behavior on color { ColorAnimation { duration: 150 } }

                    Text {
                        anchors.centerIn: parent
                        text: root.getSessionTitle(index)
                        font.family: root.font
                        font.pixelSize: 13
                        font.weight: sessionItem.isSelected ? Font.Bold : Font.Normal
                        color: sessionItem.isSelected ? "#003827" : root.textColor
                        elide: Text.ElideNone
                        wrapMode: Text.NoWrap
                    }

                    MouseArea {
                        id: itemMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            root.selectedIndex = index;
                            root.currentMode = 0;
                        }
                    }
                }
            }
        }

        // ==========================================
        // VIEW 2: POWER MENU MODE (Compact 60px, keyboard navigatable, esc to collapse)
        // ==========================================
        Item {
            anchors.fill: parent
            visible: root.currentMode === 2
            opacity: root.currentMode === 2 ? 1.0 : 0.0
            Behavior on opacity { NumberAnimation { duration: 200 } }

            ActionGrid {
                id: powerActionGrid
                anchors.centerIn: parent
                buttonSize: 42
                iconSize: 20
                spacing: 12
                iconFont: root.iconFont
                primaryColor: root.primaryColor
                surfaceColor: root.surfaceColor
                surfaceBrightColor: root.surfaceBrightColor
                textColor: root.textColor
                errorColor: root.errorColor
                errorContainerColor: root.errorContainerColor

                actions: [
                    { icon: "\ue58e", action: "suspend" },
                    { icon: "\ue094", action: "reboot" },
                    { icon: "\ue3da", action: "shutdown" }
                ]

                onEscapePressed: root.currentMode = 0

                onActionTriggered: function(item) {
                    root.currentMode = 0;
                    if (typeof sddm === "undefined") {
                        console.log("Mock SDDM power action: " + item.action);
                        return;
                    }
                    if (item.action === "suspend") sddm.suspend();
                    else if (item.action === "reboot") sddm.reboot();
                    else if (item.action === "shutdown") sddm.powerOff();
                }
            }
        }
    }
}
