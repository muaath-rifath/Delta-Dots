import QtQuick 2.15

Item {
    id: root
    anchors.fill: parent
    z: 9999

    property int radius: 24
    property color color: "#000000"

    // Top Left
    Canvas {
        id: cTopLeft
        width: root.radius
        height: root.radius
        anchors.left: parent.left
        anchors.top: parent.top
        antialiasing: true
        onPaint: {
            var ctx = getContext("2d");
            var r = root.radius;
            ctx.clearRect(0, 0, width, height);
            ctx.beginPath();
            ctx.arc(r, r, r, Math.PI, 3 * Math.PI / 2);
            ctx.lineTo(0, 0);
            ctx.closePath();
            ctx.fillStyle = root.color;
            ctx.fill();
        }
    }

    // Top Right
    Canvas {
        id: cTopRight
        width: root.radius
        height: root.radius
        anchors.right: parent.right
        anchors.top: parent.top
        antialiasing: true
        onPaint: {
            var ctx = getContext("2d");
            var r = root.radius;
            ctx.clearRect(0, 0, width, height);
            ctx.beginPath();
            ctx.arc(0, r, r, 3 * Math.PI / 2, 2 * Math.PI);
            ctx.lineTo(r, 0);
            ctx.closePath();
            ctx.fillStyle = root.color;
            ctx.fill();
        }
    }

    // Bottom Left
    Canvas {
        id: cBottomLeft
        width: root.radius
        height: root.radius
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        antialiasing: true
        onPaint: {
            var ctx = getContext("2d");
            var r = root.radius;
            ctx.clearRect(0, 0, width, height);
            ctx.beginPath();
            ctx.arc(r, 0, r, Math.PI / 2, Math.PI);
            ctx.lineTo(0, r);
            ctx.closePath();
            ctx.fillStyle = root.color;
            ctx.fill();
        }
    }

    // Bottom Right
    Canvas {
        id: cBottomRight
        width: root.radius
        height: root.radius
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        antialiasing: true
        onPaint: {
            var ctx = getContext("2d");
            var r = root.radius;
            ctx.clearRect(0, 0, width, height);
            ctx.beginPath();
            ctx.arc(0, 0, r, 0, Math.PI / 2);
            ctx.lineTo(r, r);
            ctx.closePath();
            ctx.fillStyle = root.color;
            ctx.fill();
        }
    }
}
