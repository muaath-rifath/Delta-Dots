import QtQuick 2.15
import QtGraphicalEffects 1.15

Item {
    id: root

    property bool isOpen: false
    property string iconFont: "Phosphor"
    property color surfaceColor: "#0f1512"
    property color surfaceBrightColor: "#353b37"
    property color primaryColor: "#8cd5b4"
    property color textColor: "#dee4de"
    property color errorColor: "#ffb4ab"
    property color errorContainerColor: "#93000a"

    readonly property real rCorner: 20

    anchors.top: parent.top
    anchors.horizontalCenter: parent.horizontalCenter
    z: 200

    width: notchCanvas.width
    height: root.isOpen ? 64 : 0
    clip: true

    Behavior on height {
        NumberAnimation {
            duration: 260
            easing.type: root.isOpen ? Easing.OutBack : Easing.InQuad
            easing.overshoot: root.isOpen ? 1.2 : 1.0
        }
    }

    // Outside click area to close
    MouseArea {
        width: Screen.width
        height: Screen.height
        x: -root.x
        y: -root.y
        visible: root.isOpen
        z: -1
        onClicked: root.isOpen = false
    }

    // Ambxst Liquid Drop Notch Canvas
    Canvas {
        id: notchCanvas
        width: actionGrid.implicitWidth + root.rCorner * 2 + 24
        height: root.height
        anchors.horizontalCenter: parent.horizontalCenter
        antialiasing: true

        onPaint: {
            var ctx = getContext("2d");
            ctx.reset();

            var w = width;
            var h = height;
            var rc = root.rCorner;
            var bl = 16;
            var br = 16;
            var wCenter = w - rc * 2;

            if (wCenter <= 0 || h <= 0) return;

            ctx.beginPath();
            ctx.moveTo(0, 0);

            // Left concave ear
            ctx.arc(0, rc, rc, 3 * Math.PI / 2, 2 * Math.PI, false);

            // Left wall
            ctx.lineTo(rc, h - bl);

            // Bottom-left convex curve
            ctx.arcTo(rc, h, rc + bl, h, bl);

            // Bottom horizontal line
            ctx.lineTo(rc + wCenter - br, h);

            // Bottom-right convex curve
            ctx.arcTo(rc + wCenter, h, rc + wCenter, h - br, br);

            // Right wall
            ctx.lineTo(rc + wCenter, rc);

            // Right concave ear
            ctx.arc(w, rc, rc, Math.PI, 3 * Math.PI / 2, false);

            // Close along top
            ctx.lineTo(w, 0);
            ctx.lineTo(0, 0);
            ctx.closePath();

            ctx.fillStyle = root.surfaceColor;
            ctx.fill();

            ctx.strokeStyle = root.surfaceBrightColor;
            ctx.lineWidth = 1.2;
            ctx.stroke();
        }

        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
    }

    DropShadow {
        anchors.fill: notchCanvas
        source: notchCanvas
        horizontalOffset: 0
        verticalOffset: 6
        radius: 16
        samples: 16
        color: "#90000000"
        visible: root.isOpen && notchCanvas.height > 10
        cached: true
    }

    // ActionGrid inside the liquid drop notch
    ActionGrid {
        id: actionGrid
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        buttonSize: 44
        iconSize: 20
        spacing: 8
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

        onActionTriggered: function(item) {
            root.isOpen = false;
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
