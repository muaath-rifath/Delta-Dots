import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import QtQuick.Layouts
import qs.modules.theme
import qs.config
import qs.modules.components
import qs.modules.services
import qs.modules.globals

StyledRect {
    id: root
    variant: "pane"
    radius: Styling.radius(0)
    border.width: 1
    border.color: inputArea.activeFocus ? Qt.rgba(Colors.primary.r, Colors.primary.g, Colors.primary.b, 0.55) : Colors.outlineVariant
    property alias text: inputArea.text
    property alias inputActiveFocus: inputArea.activeFocus
    property bool restoring: false
    property string draftSession: OpenCodeService.currentSessionId
    property var files: []
    implicitHeight: mainCol.implicitHeight + 20
    function focusInput() { inputArea.forceActiveFocus(); }
    function persist() {
        if (restoring || !draftSession) return;
        let drafts = Object.assign({}, OpenCodeService.drafts);
        drafts[draftSession] = inputArea.text;
        OpenCodeService.drafts = drafts;
        let attachments = Object.assign({}, OpenCodeService.attachments);
        attachments[draftSession] = files;
        OpenCodeService.attachments = attachments;
    }
    onDraftSessionChanged: {
        restoring = true;
        inputArea.text = OpenCodeService.drafts[draftSession] || "";
        files = OpenCodeService.attachments[draftSession] || [];
        restoring = false;
    }
    FileDialog {
        id: fileDialog
        title: "Attach files to OpenCode"
        fileMode: FileDialog.OpenFiles
        onAccepted: {
            let next = root.files.slice();
            selectedFiles.forEach(url => {
                let uri = url.toString();
                if (!next.some(f => f.uri === uri)) next.push({ uri: uri, name: decodeURIComponent(uri.substring(uri.lastIndexOf("/") + 1)) });
            });
            root.files = next;
            root.persist();
        }
    }
    ColumnLayout {
        id: mainCol
        anchors.fill: parent
        anchors.margins: 12
        spacing: 10
        Text {
            Layout.fillWidth: true
            visible: !!OpenCodeService.actionError
            text: OpenCodeService.actionError
            color: Colors.error
            wrapMode: Text.Wrap
            font.pixelSize: Styling.fontSize(-3)
        }
        Flickable {
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(100, Math.max(48, inputArea.implicitHeight))
            contentWidth: width; contentHeight: inputArea.implicitHeight
            clip: true
            TextArea.flickable: TextArea {
                id: inputArea
                placeholderText: OpenCodeService.currentSessionId ? "Ask OpenCode…" : "Create or choose a session"
                placeholderTextColor: Colors.outline
                font.family: Config.theme.font
                font.pixelSize: Styling.fontSize(-1)
                color: Colors.overBackground
                wrapMode: Text.Wrap
                background: null
                padding: 2
                onTextChanged: root.persist()
                Keys.onEscapePressed: event => { event.accepted = true; GlobalStates.hideAssistant(); }
                Keys.onReturnPressed: event => {
                    if (event.modifiers & Qt.ShiftModifier) event.accepted = false;
                    else { event.accepted = true; root.submitPrompt(); }
                }
            }
        }
        Flow {
            Layout.fillWidth: true
            spacing: 4
            visible: root.files.length > 0
            Repeater {
                model: root.files
                delegate: Button {
                    required property var modelData
                    required property int index
                    text: modelData.name + " ×"
                    onClicked: { root.files = root.files.filter((f, i) => i !== index); root.persist(); }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Button {
                id: attachButton
                Layout.preferredWidth: 36
                Layout.preferredHeight: 36
                padding: 0
                enabled: !!OpenCodeService.currentSessionId
                StyledToolTip { tooltipText: "Attach files"; show: attachButton.hovered }
                onClicked: fileDialog.open()
                contentItem: Text {
                    text: Icons.plus; font.family: Icons.font; font.pixelSize: 16
                    color: attachButton.hovered ? Colors.primary : Colors.overSurfaceVariant
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: Styling.radius(0)
                    color: attachButton.hovered ? Colors.surfaceBright : Colors.surface
                    border.color: attachButton.hovered ? Colors.primary : Colors.outlineVariant
                }
            }
            OpenCodeModelIsland { id: modelIsland }
            Button {
                id: planButton
                objectName: "planModeButton"
                readonly property bool planActive: OpenCodeService.currentAgent === "plan"
                readonly property bool supportsModes: OpenCodeService.availableAgents.some(a => a.id === "plan") && OpenCodeService.availableAgents.some(a => a.id === "build")
                Layout.preferredWidth: 36
                Layout.preferredHeight: 36
                padding: 0
                enabled: OpenCodeService.connected && !OpenCodeService.changingSession && !!OpenCodeService.currentSessionId && supportsModes && ["", "build", "plan"].indexOf(OpenCodeService.currentAgent) >= 0
                StyledToolTip {
                    tooltipText: !planButton.supportsModes ? "Plan or build agent unavailable" : !planButton.enabled && OpenCodeService.currentAgent !== "" && OpenCodeService.currentAgent !== "build" && OpenCodeService.currentAgent !== "plan" ? "Current agent: " + OpenCodeService.currentAgent : (planButton.planActive ? "Plan mode · click for build" : "Build mode · click for plan")
                    show: planButton.hovered
                }
                Accessible.name: planActive ? "Plan mode on" : "Plan mode off"
                onClicked: OpenCodeService.setAgent(planActive ? "build" : "plan")
                contentItem: Item {
                    Canvas {
                        id: bulbIcon
                        anchors.centerIn: parent
                        width: 20; height: 20
                        property color ink: planButton.planActive ? Colors.overPrimary : (planButton.hovered ? Colors.primary : Colors.overSurfaceVariant)
                        onInkChanged: requestPaint()
                        onPaint: {
                            let ctx = getContext("2d");
                            ctx.reset();
                            ctx.strokeStyle = ink.toString();
                            ctx.lineWidth = 1.7;
                            ctx.lineCap = "round";
                            ctx.lineJoin = "round";
                            ctx.beginPath();
                            ctx.moveTo(7, 13); ctx.bezierCurveTo(7, 11.8, 4.5, 10.8, 4.5, 7.8);
                            ctx.bezierCurveTo(4.5, 4.7, 6.9, 2.5, 10, 2.5);
                            ctx.bezierCurveTo(13.1, 2.5, 15.5, 4.7, 15.5, 7.8);
                            ctx.bezierCurveTo(15.5, 10.8, 13, 11.8, 13, 13);
                            ctx.closePath(); ctx.stroke();
                            ctx.beginPath(); ctx.moveTo(7.4, 15.2); ctx.lineTo(12.6, 15.2);
                            ctx.moveTo(8.5, 17.3); ctx.lineTo(11.5, 17.3); ctx.stroke();
                        }
                    }
                }
                background: Rectangle {
                    radius: Styling.radius(0)
                    color: planButton.planActive ? Colors.primary : (planButton.hovered ? Colors.surfaceBright : "transparent")
                    border.color: planButton.planActive || planButton.hovered ? Colors.primary : Colors.outlineVariant
                    opacity: planButton.enabled ? 1 : 0.45
                }
            }
            Item { Layout.fillWidth: true }
            Button {
                id: stopButton
                visible: OpenCodeService.isExecuting
                Layout.preferredWidth: 36; Layout.preferredHeight: 36
                padding: 0
                StyledToolTip { tooltipText: "Stop run"; show: stopButton.hovered }
                onClicked: OpenCodeService.abortTurn()
                contentItem: Item {
                    Rectangle { anchors.centerIn: parent; width: 11; height: 11; radius: 2; color: Colors.overError }
                }
                background: Rectangle { radius: Styling.radius(0); color: Colors.error }
            }
            Button {
                id: sendButton
                visible: !OpenCodeService.isExecuting
                Layout.preferredWidth: 36; Layout.preferredHeight: 36
                padding: 0
                enabled: OpenCodeService.connected && !OpenCodeService.changingSession && !!OpenCodeService.currentSessionId && !OpenCodeService.sending
                StyledToolTip { tooltipText: "Send"; show: sendButton.hovered }
                onClicked: root.submitPrompt()
                contentItem: Text {
                    text: Icons.paperPlane; font.family: Icons.font; font.pixelSize: 16
                    color: sendButton.enabled ? Colors.overPrimary : Colors.outline
                    horizontalAlignment: Text.AlignHCenter; verticalAlignment: Text.AlignVCenter
                }
                background: Rectangle {
                    radius: Styling.radius(0)
                    color: !sendButton.enabled ? Colors.surface : sendButton.hovered ? Qt.lighter(Colors.primary, 1.1) : Colors.primary
                }
            }
        }
    }
    function submitPrompt() {
        if (!OpenCodeService.connected || !draftSession || OpenCodeService.sending || OpenCodeService.changingSession || OpenCodeService.isExecuting) return;
        let sentText = inputArea.text;
        let sentFiles = files.slice();
        if (!sentText.trim() && !sentFiles.length) return;
        OpenCodeService.sendPrompt(sentText, sentFiles, function(err, id) {
            if (err) return;
            let drafts = Object.assign({}, OpenCodeService.drafts);
            let attachments = Object.assign({}, OpenCodeService.attachments);
            if (drafts[id] === sentText) drafts[id] = "";
            if (JSON.stringify(attachments[id] || []) === JSON.stringify(sentFiles)) attachments[id] = [];
            OpenCodeService.drafts = drafts;
            OpenCodeService.attachments = attachments;
            if (root.draftSession === id) {
                root.restoring = true;
                inputArea.text = drafts[id] || "";
                root.files = attachments[id] || [];
                root.restoring = false;
            }
        });
    }
}
