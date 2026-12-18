import QtQuick 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import QtGraphicalEffects 1.15

Item {
    id: root

    property string font: "Roboto Condensed"
    property string iconFont: "Phosphor"
    property color surfaceColor: "#0f1512"
    property color surfaceContainerColor: "#1b211e"
    property color surfaceBrightColor: "#353b37"
    property color primaryColor: "#8cd5b4"
    property color textColor: "#dee4de"
    property color textDimColor: "#8a938d"
    property color errorColor: "#ffb4ab"
    property color errorContainerColor: "#93000a"

    property bool authenticating: false
    property bool isError: false
    property bool showPassword: false
    property real shakeOffset: 0

    // User management
    property int selectedUserIndex: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    property string currentUserName: {
        if (userModel.count > 0 && selectedUserIndex >= 0 && selectedUserIndex < userModel.count) {
            var val = userModel.data(userModel.index(selectedUserIndex, 0), 257);
            if (val) return val;
        }
        return userModel.lastUser || ""
    }
    property string currentUserRealName: {
        if (userModel.count > 0 && selectedUserIndex >= 0 && selectedUserIndex < userModel.count) {
            var val = userModel.data(userModel.index(selectedUserIndex, 0), 258);
            if (val) return val;
        }
        return currentUserName
    }
    property string currentUserIcon: {
        if (userModel.count > 0 && selectedUserIndex >= 0 && selectedUserIndex < userModel.count) {
            var val = userModel.data(userModel.index(selectedUserIndex, 0), 260);
            if (val) return val;
        }
        return ""
    }

    signal loginRequested(string username, string password)

    function doLogin() {
        if (passwordInput.text === "" && !isError) {
            return;
        }
        authenticating = true;
        isError = false;
        loginRequested(currentUserName, passwordInput.text);
    }

    function triggerShake() {
        authenticating = false;
        isError = true;
        passwordInput.text = "";
        shakeAnimation.start();
        errorResetTimer.restart();
    }

    Timer {
        id: errorResetTimer
        interval: 1800
        onTriggered: root.isError = false
    }

    function forcePasswordFocus() {
        passwordInput.forceActiveFocus();
    }

    implicitWidth: 330
    implicitHeight: 64

    // Outer Container
    Rectangle {
        id: boxRect
        anchors.fill: parent
        radius: height / 2
        color: root.surfaceColor
        border.color: root.surfaceBrightColor
        border.width: 1

        transform: Translate {
            x: root.shakeOffset
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 8
            anchors.rightMargin: 8
            spacing: 8

            // User Avatar Container (exact same 48px height as password field)
            Item {
                id: avatarArea
                Layout.preferredWidth: 48
                Layout.preferredHeight: 48
                Layout.alignment: Qt.AlignVCenter

                Rectangle {
                    id: avatarMask
                    anchors.fill: parent
                    radius: width / 2
                    visible: false
                }

                // Avatar Background fallback
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: root.surfaceContainerColor
                    border.color: root.surfaceBrightColor
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: "\ue4c2" // Phosphor user icon
                        font.family: root.iconFont
                        font.pixelSize: 22
                        color: root.primaryColor
                        visible: avatarImage.status !== Image.Ready
                    }
                }

                Image {
                    id: avatarImage
                    anchors.fill: parent
                    source: {
                        var homeFace = "file:///home/" + root.currentUserName + "/.face.icon";
                        if (root.currentUserIcon && root.currentUserIcon !== "" && root.currentUserIcon.indexOf("usr/share/sddm/faces") === -1) {
                            return root.currentUserIcon;
                        }
                        return homeFace;
                    }
                    fillMode: Image.PreserveAspectCrop
                    smooth: true
                    mipmap: true
                    visible: false
                }

                OpacityMask {
                    anchors.fill: parent
                    source: avatarImage
                    maskSource: avatarMask
                    visible: avatarImage.status === Image.Ready
                }

                // Mint accent border around avatar
                Rectangle {
                    anchors.fill: parent
                    radius: width / 2
                    color: "transparent"
                    border.color: root.primaryColor
                    border.width: 1.5
                    opacity: 0.85
                }

                // Dropdown indicator if multiple users exist
                Rectangle {
                    visible: userModel.count > 1
                    width: 16
                    height: 16
                    radius: 8
                    color: root.primaryColor
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom

                    Text {
                        anchors.centerIn: parent
                        text: "\ue136" // Caret down
                        font.family: root.iconFont
                        font.pixelSize: 9
                        color: root.surfaceColor
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: userModel.count > 1
                    cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                    onClicked: userPopup.open()
                }
            }

            // Inner Password Pill (48px height)
            Rectangle {
                id: passwordFieldBg
                Layout.fillWidth: true
                Layout.preferredHeight: 48
                Layout.alignment: Qt.AlignVCenter
                radius: height / 2
                color: root.isError ? root.errorContainerColor : root.surfaceContainerColor
                border.color: root.isError ? root.errorColor : "transparent"
                border.width: 1

                Behavior on color {
                    ColorAnimation { duration: 250; easing.type: Easing.OutQuad }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 6
                    spacing: 8

                    // Spinner Icon (ONLY visible when authenticating, NO lock icon)
                    Item {
                        Layout.preferredWidth: root.authenticating ? 22 : 0
                        Layout.preferredHeight: 22
                        Layout.alignment: Qt.AlignVCenter
                        visible: root.authenticating

                        Text {
                            anchors.centerIn: parent
                            text: "\ueb44" // Circle notch spinner
                            font.family: root.iconFont
                            font.pixelSize: 18
                            color: root.primaryColor

                            rotation: 0
                            NumberAnimation on rotation {
                                running: root.authenticating
                                from: 0
                                to: 360
                                duration: 800
                                loops: Animation.Infinite
                            }
                        }
                    }

                    // Password Input (no lock icon before text)
                    TextField {
                        id: passwordInput
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        focus: true
                        echoMode: root.showPassword ? TextInput.Normal : TextInput.Password
                        placeholderText: root.currentUserName || "Password"
                        placeholderTextColor: root.textDimColor
                        color: root.textColor
                        font.family: root.font
                        font.pixelSize: 15
                        background: null
                        selectByMouse: true
                        enabled: !root.authenticating

                        onAccepted: root.doLogin()
                    }

                    // Show/Hide Password Eye Button
                    Item {
                        Layout.preferredWidth: 28
                        Layout.preferredHeight: 28
                        Layout.alignment: Qt.AlignVCenter
                        visible: passwordInput.text.length > 0

                        Text {
                            anchors.centerIn: parent
                            text: root.showPassword ? "\ue224" : "\ue220" // Real Eye slash / Eye
                            font.family: root.iconFont
                            font.pixelSize: 18
                            color: eyeMouse.containsMouse ? root.primaryColor : root.textDimColor
                        }

                        MouseArea {
                            id: eyeMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.showPassword = !root.showPassword
                        }
                    }

                    // Submit Button (Circle Pill with Arrow)
                    Rectangle {
                        id: submitBtn
                        Layout.preferredWidth: 36
                        Layout.preferredHeight: 36
                        Layout.alignment: Qt.AlignVCenter
                        radius: 18
                        color: submitMouse.containsMouse ? Qt.lighter(root.primaryColor, 1.1) : root.primaryColor
                        opacity: (passwordInput.text.length > 0 && !root.authenticating) ? 1.0 : 0.4

                        Behavior on opacity {
                            NumberAnimation { duration: 150 }
                        }

                        Text {
                            anchors.centerIn: parent
                            text: "\ue06c" // Arrow right
                            font.family: root.iconFont
                            font.pixelSize: 16
                            font.bold: true
                            color: root.surfaceColor
                        }

                        MouseArea {
                            id: submitMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            enabled: !root.authenticating
                            onClicked: root.doLogin()
                        }
                    }
                }
            }
        }
    }

    DropShadow {
        anchors.fill: boxRect
        source: boxRect
        horizontalOffset: 0
        verticalOffset: 6
        radius: 16
        samples: 16
        color: "#60000000"
        cached: true
    }

    // Shake animation on auth failure
    SequentialAnimation {
        id: shakeAnimation
        NumberAnimation { target: root; property: "shakeOffset"; to: 12; duration: 50; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeOffset"; to: -12; duration: 80; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeOffset"; to: 10; duration: 80; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeOffset"; to: -10; duration: 80; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeOffset"; to: 6; duration: 50; easing.type: Easing.InOutQuad }
        NumberAnimation { target: root; property: "shakeOffset"; to: 0; duration: 50; easing.type: Easing.InOutQuad }
    }

    // User selection popup (if more than one user exists)
    Popup {
        id: userPopup
        x: avatarArea.x
        y: -height - 10
        width: 200
        height: Math.min(200, userListView.contentHeight + 16)
        padding: 8
        closePolicy: Popup.CloseOnEscape | Popup.CloseOnPressOutside

        background: Rectangle {
            color: root.surfaceColor
            radius: 16
            border.color: root.surfaceBrightColor
            border.width: 1

            layer.enabled: true
            layer.effect: DropShadow {
                horizontalOffset: 0
                verticalOffset: 6
                radius: 16
                samples: 16
                color: "#80000000"
            }
        }

        ListView {
            id: userListView
            anchors.fill: parent
            model: userModel
            clip: true
            delegate: ItemDelegate {
                width: parent.width
                height: 38
                highlighted: root.selectedUserIndex === index

                background: Rectangle {
                    color: highlighted ? root.surfaceBrightColor : (hovered ? root.surfaceContainerColor : "transparent")
                    radius: 10
                }

                contentItem: RowLayout {
                    spacing: 8
                    Text {
                        text: "\ue4c2"
                        font.family: root.iconFont
                        font.pixelSize: 15
                        color: highlighted ? root.primaryColor : root.textColor
                    }
                    Text {
                        Layout.fillWidth: true
                        text: name
                        font.family: root.font
                        font.pixelSize: 13
                        color: root.textColor
                        elide: Text.ElideRight
                    }
                }

                onClicked: {
                    root.selectedUserIndex = index;
                    userPopup.close();
                    passwordInput.forceActiveFocus();
                }
            }
        }
    }

    Component.onCompleted: {
        passwordInput.forceActiveFocus();
    }
}
