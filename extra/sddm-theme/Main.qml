import QtQuick 2.15
import QtQuick.Window 2.15
import QtQuick.Controls 2.15
import QtQuick.Layouts 1.15
import QtGraphicalEffects 1.15
import "components"

Item {
    id: root

    width: Screen.width
    height: Screen.height

    // Font Loaders for guaranteed standalone rendering
    FontLoader {
        id: leagueGothicLoader
        source: "fonts/LeagueGothic.ttf"
    }

    FontLoader {
        id: phosphorLoader
        source: "fonts/Phosphor-Bold.ttf"
    }

    readonly property string clockFontFamily: leagueGothicLoader.name || config.ClockFont || "League Gothic"
    readonly property string textFontFamily: config.Font || "Roboto Condensed"
    readonly property string iconFontFamily: phosphorLoader.name || config.IconFont || "Phosphor"

    readonly property color colBackground: config.BackgroundColor || "#0a0e0c"
    readonly property color colSurface: config.SurfaceColor || "#0f1512"
    readonly property color colSurfaceContainer: config.SurfaceContainerColor || "#1b211e"
    readonly property color colSurfaceBright: config.SurfaceBrightColor || "#353b37"
    readonly property color colPrimary: config.PrimaryColor || "#8cd5b4"
    readonly property color colPrimaryFixed: config.PrimaryFixedColor || "#a7f2cf"
    readonly property color colPrimaryFixedDim: config.PrimaryFixedDimColor || "#8cd5b4"
    readonly property color colText: config.TextColor || "#dee4de"
    readonly property color colTextDim: config.TextDimColor || "#8a938d"
    readonly property color colError: config.ErrorColor || "#ffb4ab"
    readonly property color colErrorContainer: config.ErrorContainerColor || "#93000a"

    // Background Layer
    Item {
        id: bgContainer
        anchors.fill: parent

        Image {
            id: bgImage
            anchors.fill: parent
            source: {
                var bg = config.Background || "assets/background.jpg";
                if (bg.indexOf("://") !== -1) return bg;
                if (bg.charAt(0) === "/") return "file://" + bg;
                return bg;
            }
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: true
            mipmap: true
            smooth: true
            visible: !(config.Blur === "true")
        }

        FastBlur {
            id: bgBlur
            anchors.fill: bgImage
            source: bgImage
            radius: parseInt(config.BlurRadius) || 32
            cached: true
            visible: config.Blur === "true"
        }

        // Ambient Dim Overlay
        Rectangle {
            anchors.fill: parent
            color: "#000000"
            opacity: parseFloat(config.DimOpacity) || 0.35
        }
    }

    // UI Content Layer with Zoom/Fade Exit Animation
    FocusScope {
        id: contentLayer
        anchors.fill: parent
        opacity: 1
        scale: 1
        focus: true

        Behavior on opacity {
            NumberAnimation { duration: 400; easing.type: Easing.OutQuad }
        }
        Behavior on scale {
            NumberAnimation { duration: 400; easing.type: Easing.OutCubic }
        }

        // Global Keyboard Controls
        Keys.onPressed: function(event) {
            // Ctrl+Alt+Del or Super+Delete -> Open Power Menu in Notch
            var isCtrlAltDel = (event.modifiers & Qt.ControlModifier) && (event.modifiers & Qt.AltModifier) && (event.key === Qt.Key_Delete);
            var isSuperDel = (event.modifiers & Qt.MetaModifier) && (event.key === Qt.Key_Delete);
            if (isCtrlAltDel || isSuperDel) {
                sessionMenu.currentMode = 2;
                event.accepted = true;
                return;
            }

            // Escape -> Collapse any open menu & return focus to password field
            if (event.key === Qt.Key_Escape) {
                if (sessionMenu.isExpanded) {
                    sessionMenu.currentMode = 0;
                    loginBox.forcePasswordFocus();
                    event.accepted = true;
                    return;
                }
            }
        }

        // Full-screen click interceptor to close any open menu when clicking outside
        MouseArea {
            anchors.fill: parent
            z: 50
            visible: sessionMenu.isExpanded
            onClicked: {
                sessionMenu.currentMode = 0;
                loginBox.forcePasswordFocus();
            }
        }

        // ==========================================
        // Ambxst Liquid Drop Notch (Center Top)
        // Combines Session Switcher & Power Menu with
        // smooth dual-axis width & height expansion
        // ==========================================
        SessionMenu {
            id: sessionMenu
            anchors.top: parent.top
            anchors.horizontalCenter: parent.horizontalCenter
            font: root.textFontFamily
            iconFont: root.iconFontFamily
            surfaceColor: root.colSurface
            surfaceContainerColor: root.colSurfaceContainer
            surfaceBrightColor: root.colSurfaceBright
            primaryColor: root.colPrimary
            textColor: root.colText
            textDimColor: root.colTextDim
            errorColor: root.colError
            errorContainerColor: root.colErrorContainer
        }

        // ==========================================
        // Ambxst Top Bar
        // Left: Battery/Performance Pill
        // Right: Power Menu Button
        // Both buttons at topMargin 8 (bottom at 44px), aligned with Notch's bottom
        // ==========================================
        Item {
            id: topBar
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.topMargin: 5
            anchors.leftMargin: 16
            anchors.rightMargin: 16
            height: 36
            z: 20

            // LEFT: Battery & Performance Profile Indicator
            BatteryPill {
                id: batteryPill
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                font: root.textFontFamily
                iconFont: root.iconFontFamily
                surfaceColor: root.colSurface
                surfaceContainerColor: root.colSurfaceContainer
                surfaceBrightColor: root.colSurfaceBright
                primaryColor: root.colPrimary
                textColor: root.colText
                textDimColor: root.colTextDim
            }

            // RIGHT: Power Button (triggers the liquid drop notch into Power Mode)
            PowerMenu {
                id: powerMenu
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                isActive: sessionMenu.currentMode === 2
                onTogglePowerMode: sessionMenu.currentMode = (sessionMenu.currentMode === 2 ? 0 : 2)
                iconFont: root.iconFontFamily
                surfaceColor: root.colSurface
                surfaceBrightColor: root.colSurfaceBright
                textColor: root.colText
                errorColor: root.colError
            }
        }

        // ==========================================
        // Center Ambxst Staggered Clock
        // ==========================================
        Clock {
            id: centerClock
            anchors.centerIn: parent
            anchors.verticalCenterOffset: -20
            clockFont: root.clockFontFamily
            textFont: root.textFontFamily
            primaryFixedColor: root.colPrimaryFixed
            primaryFixedDimColor: root.colPrimaryFixedDim
            textColor: root.colText
            is12Hour: config.Clock12Hour === "true"
            showDate: config.ShowDate === "true"
            dateFormat: config.DateFormat || "dddd, MMMM d"
        }

        // ==========================================
        // Bottom Ambxst Pill Login Box
        // ==========================================
        LoginBox {
            id: loginBox
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 48
            anchors.horizontalCenter: parent.horizontalCenter
            font: root.textFontFamily
            iconFont: root.iconFontFamily
            surfaceColor: root.colSurface
            surfaceContainerColor: root.colSurfaceContainer
            surfaceBrightColor: root.colSurfaceBright
            primaryColor: root.colPrimary
            textColor: root.colText
            textDimColor: root.colTextDim
            errorColor: root.colError
            errorContainerColor: root.colErrorContainer

            onLoginRequested: function(username, password) {
                if (typeof sddm !== "undefined") {
                    sddm.login(username, password, sessionMenu.selectedIndex);
                } else {
                    console.log("Mock SDDM Login: " + username + " with session " + sessionMenu.selectedIndex);
                }
            }
        }
    }

    // Ambxst Signature Rounded Screen Corners Overlay
    ScreenCorners {
        id: screenCorners
        visible: config.EnableCorners === "true"
        radius: parseInt(config.CornerRadius) || 24
        color: "#000000"
    }

    // Success Animation (Zoom + Fade)
    SequentialAnimation {
        id: successAnim
        ParallelAnimation {
            NumberAnimation { target: contentLayer; property: "opacity"; to: 0; duration: 400; easing.type: Easing.OutQuad }
            NumberAnimation { target: contentLayer; property: "scale"; to: 1.15; duration: 400; easing.type: Easing.OutCubic }
        }
    }

    // SDDM Event Handlers
    Connections {
        target: (typeof sddm !== "undefined") ? sddm : null
        function onLoginSucceeded() {
            successAnim.start();
        }
        function onLoginFailed() {
            loginBox.triggerShake();
        }
    }
}
