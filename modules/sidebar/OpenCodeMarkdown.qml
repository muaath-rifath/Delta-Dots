import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.modules.theme
import qs.config

ColumnLayout {
    id: root
    property string text: ""
    spacing: 8

    // Keep fenced code separate so long lines can scroll without clipping the prose.
    function blocks(source) {
        let lines = source.split("\n"), result = [], buffer = [], fence = "", language = "";
        function flush(code) {
            if (buffer.length) result.push({ code: code, text: buffer.join("\n"), language: language });
            buffer = [];
        }
        for (let line of lines) {
            let match = line.match(/^ {0,3}(`{3,}|~{3,})(.*)$/);
            if (!fence && match) {
                flush(false);
                fence = match[1];
                language = match[2].trim();
            } else if (fence && match && match[1][0] === fence[0] && match[1].length >= fence.length && !match[2].trim()) {
                flush(true);
                fence = "";
                language = "";
            } else buffer.push(line);
        }
        flush(!!fence);
        return result;
    }

    Repeater {
        model: root.blocks(root.text)
        delegate: Loader {
            required property var modelData
            Layout.fillWidth: true
            sourceComponent: modelData.code ? codeBlock : proseBlock
            Component {
                id: proseBlock
                Text {
                    text: modelData.text
                    textFormat: Text.MarkdownText
                    font.family: Config.theme.font
                    color: Colors.overBackground
                    wrapMode: Text.Wrap
                    onLinkActivated: link => Qt.openUrlExternally(link)
                }
            }
            Component {
                id: codeBlock
                Rectangle {
                    implicitHeight: codeColumn.implicitHeight + 20
                    radius: Styling.radius(-3)
                    color: Colors.surfaceContainer
                    border.color: Colors.outlineVariant
                    ColumnLayout {
                        id: codeColumn
                        anchors.fill: parent
                        anchors.margins: 10
                        spacing: 6
                        Text {
                            visible: !!modelData.language
                            text: modelData.language
                            color: Colors.outline
                            font.family: Config.theme.font
                            font.pixelSize: Styling.fontSize(-3)
                        }
                        Flickable {
                            Layout.fillWidth: true
                            Layout.preferredHeight: codeText.implicitHeight + (codeText.implicitWidth > width ? 10 : 0)
                            contentWidth: Math.max(width, codeText.implicitWidth)
                            contentHeight: codeText.implicitHeight
                            flickableDirection: Flickable.HorizontalFlick
                            boundsBehavior: Flickable.StopAtBounds
                            clip: true
                            ScrollBar.horizontal: ScrollBar { policy: ScrollBar.AsNeeded }
                            TextEdit {
                                id: codeText
                                text: modelData.text
                                readOnly: true
                                selectByMouse: true
                                textFormat: TextEdit.PlainText
                                wrapMode: TextEdit.NoWrap
                                color: Colors.overSurface
                                font.family: "monospace"
                                font.pixelSize: Styling.fontSize(-2)
                            }
                        }
                    }
                }
            }
        }
    }
}
