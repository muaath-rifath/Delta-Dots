import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.modules.theme
import qs.config
import qs.modules.components
import qs.modules.services

Flickable {
    id: root
    property alias scrollBar: timelineScrollBar
    property bool followBottom: true
    property real previousContentHeight: 0
    clip: true
    onContentYChanged: followBottom = contentY + height >= previousContentHeight - 60
    onHeightChanged: {
        if (followBottom) Qt.callLater(() => { contentY = Math.max(0, contentHeight - height); });
    }
    onContentHeightChanged: {
        let shouldFollow = followBottom;
        previousContentHeight = contentHeight;
        if (shouldFollow) Qt.callLater(() => { contentY = Math.max(0, contentHeight - height); });
    }
    Connections {
        target: OpenCodeService
        function onCurrentSessionIdChanged() { root.followBottom = true; }
    }
    contentWidth: width
    contentHeight: content.implicitHeight + 32
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: OpenCodeScrollBar {
        id: timelineScrollBar
    }
    function describe(message) {
        let result = [];
        if (message.type === "user") {
            result.push(message.text || "");
            (message.files || []).forEach(f => result.push("📎 " + (f.name || f.uri)));
        } else if (message.type === "assistant") {
            let live = OpenCodeService.liveText[message.id] || "";
            let saved = (message.content || []).filter(p => p.type === "text").map(p => p.text || "").join("");
            let liveShown = false;
            (message.content || []).forEach(p => {
                if (p.type === "text") {
                    if (live.length > saved.length) { if (!liveShown) result.push(live); liveShown = true; }
                    else result.push(p.text || "");
                }
                else if (p.type === "tool") {
                    let status = p.state ? p.state.status : "pending";
                    let detail = p.state && p.state.error ? " — " + JSON.stringify(p.state.error) : "";
                    result.push("⚙ " + p.name + " · " + status + detail);
                }
            });
            if (live.length > saved.length && !liveShown) result.push(live);
            if (message.error) result.push("Error: " + JSON.stringify(message.error));
        } else if (message.type === "idle") {
            result.push(message.outcome || "Completed");
            if (message.error) result.push(JSON.stringify(message.error));
        } else if (message.type === "shell") result.push("$ " + message.command + " · " + message.status + "\n" + (message.output ? message.output.output : ""));
        else if (message.text) result.push(message.text);
        else if (message.type === "model-switched") result.push("Model: " + message.model.providerID + "/" + message.model.id);
        else if (message.type === "agent-switched") result.push("Agent: " + message.agent);
        else if (message.type === "location-switched") result.push("Workspace: " + message.location.directory);
        else if (message.type === "compaction") result.push("Compaction: " + message.status);
        return result.filter(x => x).join("\n\n");
    }
    ColumnLayout {
        id: content
        x: 16; y: 16
        width: Math.max(0, root.width - 32)
        spacing: 18
        Text {
            Layout.fillWidth: true
            visible: !!OpenCodeService.connectionError
            text: "OpenCode: " + OpenCodeService.connectionError
            color: Colors.error
            wrapMode: Text.Wrap
        }
        RowLayout {
            visible: !!OpenCodeService.connectionError
            Button { text: "Reconnect"; onClicked: OpenCodeService.reconnect() }
            Button { text: "Start service"; onClicked: OpenCodeService.start() }
        }
        Text {
            Layout.fillWidth: true
            visible: OpenCodeService.connected && !OpenCodeService.currentSessionId
            text: "Create a session or choose one from history."
            color: Colors.overSurfaceVariant
            wrapMode: Text.Wrap
        }
        Text {
            Layout.fillWidth: true
            visible: OpenCodeService.connected && !!OpenCodeService.currentSessionId && !OpenCodeService.currentMessages.length
            text: "No messages yet. Start a conversation below."
            color: Colors.overSurfaceVariant
            wrapMode: Text.Wrap
        }
        Repeater {
            model: OpenCodeService.currentMessages
            delegate: ColumnLayout {
                id: messageItem
                required property var modelData
                readonly property string body: root.describe(modelData)
                readonly property bool isUser: modelData.type === "user"
                readonly property bool isAssistant: modelData.type === "assistant"
                readonly property bool isStatus: modelData.type === "idle"
                readonly property bool isMarkdown: isAssistant || ["system", "synthetic", "skill"].indexOf(modelData.type) >= 0
                readonly property var reasoningParts: isAssistant ? (modelData.content || []).filter(p => p.type === "reasoning" && p.text) : []
                Layout.fillWidth: true
                visible: !!body || reasoningParts.length > 0
                spacing: 6

                RowLayout {
                    visible: messageItem.isAssistant
                    Layout.fillWidth: true
                    spacing: 7
                    Rectangle {
                        Layout.preferredWidth: 23; Layout.preferredHeight: 23
                        radius: Styling.radius(-4)
                        color: Qt.rgba(Colors.primary.r, Colors.primary.g, Colors.primary.b, 0.15)
                        Text {
                            anchors.centerIn: parent
                            text: Icons.sparkle; font.family: Icons.font; font.pixelSize: 12
                            color: Colors.primary
                        }
                    }
                    Text {
                        text: "OpenCode"
                        color: Colors.overSurface
                        font.family: Config.theme.font
                        font.pixelSize: Styling.fontSize(-2)
                        font.weight: Font.DemiBold
                    }
                }
                Item {
                    Layout.fillWidth: true
                    visible: messageItem.isUser
                    implicitHeight: userBubble.height
                    Rectangle {
                        id: userBubble
                        width: parent.width * 0.88
                        height: userBody.implicitHeight + 22
                        anchors.right: parent.right
                        radius: Styling.radius(0)
                        color: Colors.surfaceContainerHigh
                        border.color: Colors.outlineVariant
                        OpenCodeMarkdown {
                            id: userBody
                            x: 11; y: 11
                            width: parent.width - 22
                            text: messageItem.isUser ? messageItem.body : ""
                        }
                    }
                }
                Text {
                    Layout.fillWidth: true
                    visible: messageItem.isMarkdown && !messageItem.isAssistant
                    text: messageItem.modelData.type === "system" ? "System" : messageItem.modelData.type === "skill" ? "Skill" : "Note"
                    color: Colors.outline
                    font.family: Config.theme.font
                    font.pixelSize: Styling.fontSize(-2)
                    font.weight: Font.DemiBold
                }
                Repeater {
                    model: messageItem.reasoningParts
                    delegate: ColumnLayout {
                        required property var modelData
                        property bool expanded: false
                        Layout.fillWidth: true
                        spacing: 6
                        Button {
                            id: reasoningButton
                            objectName: "reasoningToggle"
                            flat: true
                            padding: 0
                            leftPadding: 2
                            rightPadding: 8
                            implicitHeight: 26
                            onClicked: parent.expanded = !parent.expanded
                            contentItem: Text {
                                text: (reasoningButton.parent.expanded ? "▾" : "▸") + "  Reasoning"
                                color: reasoningButton.hovered ? Colors.primary : Colors.outline
                                font.family: Config.theme.font
                                font.pixelSize: Styling.fontSize(-2)
                                verticalAlignment: Text.AlignVCenter
                            }
                            background: Item {}
                        }
                        OpenCodeMarkdown {
                            Layout.fillWidth: true
                            visible: parent.expanded
                            text: parent.expanded ? modelData.text : ""
                        }
                    }
                }
                OpenCodeMarkdown {
                    Layout.fillWidth: true
                    visible: messageItem.isMarkdown && !!messageItem.body
                    text: messageItem.isMarkdown ? messageItem.body : ""
                }
                Text {
                    Layout.fillWidth: true
                    visible: !messageItem.isUser && !messageItem.isMarkdown
                    color: messageItem.isStatus ? Colors.outline : Colors.overSurfaceVariant
                    font.family: Config.theme.font
                    font.pixelSize: Styling.fontSize(-2)
                    textFormat: Text.PlainText
                    wrapMode: Text.Wrap
                    text: messageItem.isStatus ? (messageItem.modelData.outcome === "succeeded" ? "Completed" : messageItem.body) : messageItem.modelData.type + ": " + messageItem.body
                }
            }
        }
        Repeater {
            model: Object.keys(OpenCodeService.liveText).filter(id => !OpenCodeService.currentMessages.some(m => m.id === id) && OpenCodeService.liveText[id])
            delegate: OpenCodeMarkdown {
                required property string modelData
                Layout.fillWidth: true
                text: OpenCodeService.liveText[modelData]
            }
        }
        Text {
            visible: OpenCodeService.isExecuting
            text: "OpenCode is working…"
            color: Colors.primary
        }
        Repeater {
            model: OpenCodeService.permissions
            delegate: StyledRect {
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: permissionColumn.implicitHeight + 20
                variant: "pane"
                ColumnLayout {
                    id: permissionColumn
                    anchors.fill: parent; anchors.margins: 10
                    Text { Layout.fillWidth: true; text: "Permission requested: " + modelData.action; color: Colors.primary; font.bold: true; wrapMode: Text.Wrap }
                    Text { Layout.fillWidth: true; text: (modelData.message || "") + "\n" + (modelData.resources || []).join("\n"); color: Colors.overSurface; wrapMode: Text.Wrap }
                    RowLayout {
                        Button { text: "Allow once"; onClicked: OpenCodeService.replyPermission(modelData, "once") }
                        Button { text: "Always"; onClicked: OpenCodeService.replyPermission(modelData, "always") }
                        Button { text: "Reject"; onClicked: OpenCodeService.replyPermission(modelData, "reject") }
                    }
                }
            }
        }
        Repeater {
            model: OpenCodeService.forms
            OpenCodeForm { required property var modelData; Layout.fillWidth: true; form: modelData }
        }
    }
}
