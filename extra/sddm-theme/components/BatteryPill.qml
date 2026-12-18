import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import QtGraphicalEffects 1.15

Item {
    id: root

    property string font: "Roboto Condensed"
    property string iconFont: "Phosphor"
    property color surfaceColor: "#0f1512"
    property color surfaceContainerColor: "#18201b"
    property color surfaceBrightColor: "#26322b"
    property color primaryColor: "#8cd5b4"
    property color cyanAccent: "#83d5c4"
    property color textColor: "#dee4de"
    property color textDimColor: "#8a938d"

    property real percentage: 100
    property int selectedProfile: 2 // 0: power-saver (leaf), 1: balanced (scale), 2: performance (rocket)
    property real rightOffset: 44 // Offset to align popup right edge with rightmost bar button

    readonly property var profiles: [
        { name: "power-saver", icon: "\ue2da", label: "Power Save" },
        { name: "balanced", icon: "\ue750", label: "Balanced" },
        { name: "performance", icon: "\ue3fe", label: "Performance" }
    ]

    implicitWidth: 36
    implicitHeight: 36

    property bool _justClosed: false
    Timer {
        id: closeTimer
        interval: 250
        onTriggered: root._justClosed = false
    }

    Connections {
        target: popup
        function onAboutToHide() {
            root._justClosed = true;
            closeTimer.restart();
        }
    }

    // Bar Button: Exact 1-to-1 matching Image 1
    Rectangle {
        id: btn
        anchors.fill: parent
        radius: height / 2
        color: (popup.visible || mouseArea.containsMouse) ? root.surfaceBrightColor : root.surfaceColor
        border.color: "#353b37"
        border.width: 1

        Behavior on color { ColorAnimation { duration: 150 } }

        // Arc Canvas
        Canvas {
            id: arcCanvas
            width: 30
            height: 30
            anchors.centerIn: parent
            antialiasing: true

            onPaint: {
                var ctx = getContext("2d");
                ctx.reset();

                var cx = width / 2;
                var cy = height / 2;
                var radius = 11.5;
                var lineWidth = 2.8;
                var gapAngle = 45;

                ctx.lineCap = "round";

                var baseStartAngle = (Math.PI / 2) + (gapAngle * Math.PI / 180);
                var totalAngleRad = (360 - 2 * gapAngle) * Math.PI / 180;
                var progressAngleRad = (root.percentage / 100) * totalAngleRad;

                // Track
                ctx.strokeStyle = "#404944";
                ctx.lineWidth = lineWidth;
                ctx.beginPath();
                ctx.arc(cx, cy, radius, baseStartAngle + progressAngleRad, baseStartAngle + totalAngleRad, false);
                ctx.stroke();

                // Progress Arc in mint green
                ctx.strokeStyle = root.primaryColor;
                ctx.lineWidth = lineWidth;
                ctx.beginPath();
                ctx.arc(cx, cy, radius, baseStartAngle, baseStartAngle + progressAngleRad, false);
                ctx.stroke();
            }
        }

        // Center Icon: Plug icon \ueb5c matching Image 1
        Text {
            anchors.centerIn: parent
            text: "\ueb5c" // Phosphor plug icon
            font.family: root.iconFont
            font.pixelSize: 14
            color: root.textColor
        }

        MouseArea {
            id: mouseArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                if (root._justClosed) {
                    root._justClosed = false;
                    return;
                }
                if (popup.visible) {
                    popup.close();
                } else {
                    popup.open();
                }
            }
        }
    }

    DropShadow {
        anchors.fill: btn
        source: btn
        horizontalOffset: 0
        verticalOffset: 3
        radius: 10
        samples: 10
        color: "#50000000"
        cached: true
    }

    // Popup: Sized to 240px and left-aligned below the battery button
    Popup {
        id: popup
        x: 0 // Left-aligned with the battery button on the left of the top bar
        y: btn.height + 6
        width: 240
        height: 110
        padding: 0
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        transformOrigin: Item.TopLeft

        enter: Transition {
            NumberAnimation { property: "opacity"; from: 0.0; to: 1.0; duration: 180; easing.type: Easing.OutQuad }
            NumberAnimation { property: "scale"; from: 0.9; to: 1.0; duration: 180; easing.type: Easing.OutBack; easing.overshoot: 1.15 }
        }
        exit: Transition {
            NumberAnimation { property: "opacity"; from: 1.0; to: 0.0; duration: 120; easing.type: Easing.InQuad }
            NumberAnimation { property: "scale"; from: 1.0; to: 0.9; duration: 120; easing.type: Easing.InQuad }
        }

        background: Rectangle {
            color: root.surfaceColor
            radius: 18
            border.color: "#2c3530"
            border.width: 1

            layer.enabled: true
            layer.effect: DropShadow {
                horizontalOffset: 0
                verticalOffset: 6
                radius: 16
                samples: 16
                color: "#90000000"
            }
        }

        contentItem: Item {
            anchors.fill: parent

            ColumnLayout {
                anchors.fill: parent
                anchors.margins: 10 // Generous 10px padding from the outer card border
                spacing: 6

                // Top Status Card
                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 50
                    radius: 12
                    color: root.surfaceContainerColor

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 12
                        anchors.rightMargin: 14
                        spacing: 12

                        // Battery charging icon \ue0bc
                        Text {
                            text: "\ue0bc"
                            font.family: root.iconFont
                            font.pixelSize: 22
                            color: root.primaryColor
                            Layout.alignment: Qt.AlignVCenter
                        }

                        // Status text column
                        ColumnLayout {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignVCenter
                            spacing: 1

                            Text {
                                text: "Full"
                                font.family: root.font
                                font.pixelSize: 13
                                font.weight: Font.Bold
                                color: root.textColor
                            }

                            Text {
                                text: "Fully charged"
                                font.family: root.font
                                font.pixelSize: 11
                                color: root.cyanAccent
                            }
                        }

                        // Percentage 100% in mint
                        Text {
                            text: Math.round(root.percentage) + "%"
                            font.family: root.font
                            font.pixelSize: 15
                            font.weight: Font.Bold
                            color: root.primaryColor
                            Layout.alignment: Qt.AlignVCenter
                        }
                    }
                }

                // Bottom Profile Buttons Row (30px height, 19px icons)
                RowLayout {
                    Layout.fillWidth: true
                    Layout.preferredHeight: 30
                    spacing: 5

                    Repeater {
                        model: root.profiles

                        delegate: Item {
                            id: profItem
                            Layout.fillWidth: true
                            Layout.fillHeight: true

                            readonly property bool isSelected: root.selectedProfile === index
                            property bool isHovered: false
                            readonly property bool isFirst: index === 0
                            readonly property bool isLast: index === root.profiles.length - 1

                            readonly property real pillRadius: height / 2 // 15px for pill
                            readonly property real squircleRadius: 5 // 5px squared off on inner side

                            property real targetTl: isSelected ? (isFirst ? pillRadius : squircleRadius) : pillRadius
                            property real targetBl: isSelected ? (isFirst ? pillRadius : squircleRadius) : pillRadius
                            property real targetTr: isSelected ? (isLast ? pillRadius : squircleRadius) : pillRadius
                            property real targetBr: isSelected ? (isLast ? pillRadius : squircleRadius) : pillRadius

                            property real animTl: targetTl
                            property real animBl: targetBl
                            property real animTr: targetTr
                            property real animBr: targetBr

                            Behavior on animTl { NumberAnimation { duration: 200; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }
                            Behavior on animBl { NumberAnimation { duration: 200; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }
                            Behavior on animTr { NumberAnimation { duration: 200; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }
                            Behavior on animBr { NumberAnimation { duration: 200; easing.type: Easing.OutBack; easing.overshoot: 1.25 } }

                            property color currentColor: isSelected ? root.primaryColor : (isHovered ? root.surfaceBrightColor : root.surfaceContainerColor)
                            Behavior on currentColor { ColorAnimation { duration: 150 } }

                            onAnimTlChanged: canvasBg.requestPaint()
                            onAnimBlChanged: canvasBg.requestPaint()
                            onAnimTrChanged: canvasBg.requestPaint()
                            onAnimBrChanged: canvasBg.requestPaint()
                            onCurrentColorChanged: canvasBg.requestPaint()

                            Canvas {
                                id: canvasBg
                                anchors.fill: parent
                                antialiasing: true

                                onPaint: {
                                    var ctx = getContext("2d");
                                    ctx.reset();

                                    var x = 0, y = 0, w = width, h = height;
                                    var tl = profItem.animTl;
                                    var tr = profItem.animTr;
                                    var br = profItem.animBr;
                                    var bl = profItem.animBl;

                                    ctx.beginPath();
                                    ctx.moveTo(x + tl, y);
                                    ctx.lineTo(x + w - tr, y);
                                    ctx.arcTo(x + w, y, x + w, y + tr, tr);
                                    ctx.lineTo(x + w, y + h - br);
                                    ctx.arcTo(x + w, y + h, x + w - br, y + h, br);
                                    ctx.lineTo(x + bl, y + h);
                                    ctx.arcTo(x, y + h, x, y + h - bl, bl);
                                    ctx.lineTo(x, y + tl);
                                    ctx.arcTo(x, y, x + tl, y, tl);
                                    ctx.closePath();

                                    ctx.fillStyle = profItem.currentColor;
                                    ctx.fill();
                                }
                            }

                            // Prominent 19px icon
                            Text {
                                anchors.centerIn: parent
                                text: modelData.icon
                                font.family: root.iconFont
                                font.pixelSize: 19
                                color: profItem.isSelected ? "#003827" : root.textColor

                                Behavior on color { ColorAnimation { duration: 150 } }
                            }

                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: profItem.isHovered = true
                                onExited: profItem.isHovered = false
                                onClicked: root.selectedProfile = index
                            }
                        }
                    }
                }
            }
        }
    }
}
