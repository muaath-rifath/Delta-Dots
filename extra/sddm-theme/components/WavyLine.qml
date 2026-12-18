import QtQuick 2.15

Canvas {
    id: root

    property color color: "#8cd5b4"
    property real lineWidth: 2.0
    property real frequency: 2.5
    property real amplitude: 3.0
    property real speed: 1.0
    property bool running: true

    antialiasing: true

    onPaint: {
        var ctx = getContext("2d");
        ctx.clearRect(0, 0, width, height);
        if (width <= 0 || height <= 0) return;

        var phase = (Date.now() / 320.0) * root.speed;
        var centerY = height / 2;

        ctx.strokeStyle = root.color;
        ctx.lineWidth = root.lineWidth;
        ctx.lineCap = "round";
        ctx.lineJoin = "round";
        ctx.beginPath();

        for (var x = 0; x <= width; x += 2) {
            var waveY = centerY + root.amplitude * Math.sin((x / width) * root.frequency * Math.PI * 2 + phase);
            if (x === 0) {
                ctx.moveTo(x, waveY);
            } else {
                ctx.lineTo(x, waveY);
            }
        }
        ctx.stroke();
    }

    Timer {
        interval: 33 // 30 FPS smooth wave animation
        running: root.running && root.visible
        repeat: true
        onTriggered: root.requestPaint()
    }
}
