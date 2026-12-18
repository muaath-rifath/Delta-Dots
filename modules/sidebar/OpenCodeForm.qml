import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import qs.modules.theme
import qs.config
import qs.modules.components
import qs.modules.services

StyledRect {
    id: root
    required property var form
    property var values: ({})
    variant: "pane"
    implicitHeight: column.implicitHeight + 20
    function setValue(key, value) {
        let next = Object.assign({}, values);
        next[key] = value;
        values = next;
    }
    function fieldVisible(field) {
        if (field.hidden) return false;
        return (field.when || []).every(condition => condition.op === "eq" ? values[condition.key] === condition.value : values[condition.key] !== condition.value);
    }
    function submit() {
        let answer = {};
        for (let field of form.fields) {
            if (!fieldVisible(field) || field.type === "external") continue;
            let value = values[field.key];
            if (field.required && (value === undefined || value === "" || (Array.isArray(value) && !value.length))) {
                OpenCodeService.actionError = "Answer the required field: " + (field.title || field.key);
                return;
            }
            if ((field.type === "number" || field.type === "integer") && value !== undefined && value !== "" && (!isFinite(value) || (field.type === "integer" && Math.floor(value) !== value))) {
                OpenCodeService.actionError = "Enter a valid " + field.type + " for " + (field.title || field.key);
                return;
            }
            if (value !== undefined && value !== "") answer[field.key] = value;
        }
        OpenCodeService.replyForm(form, answer);
    }
    ColumnLayout {
        id: column
        anchors.fill: parent
        anchors.margins: 10
        Text { Layout.fillWidth: true; text: root.form.title; color: Colors.primary; font.bold: true; wrapMode: Text.Wrap }
        Repeater {
            model: root.form.fields
            delegate: ColumnLayout {
                id: fieldDelegate
                required property var modelData
                property var field: modelData
                Layout.fillWidth: true
                visible: root.fieldVisible(field)
                Component.onCompleted: {
                    if (field.default !== undefined) root.setValue(field.key, field.default);
                    else if (field.type === "boolean") root.setValue(field.key, false);
                }
                Text { Layout.fillWidth: true; text: (fieldDelegate.field.title || fieldDelegate.field.key) + (fieldDelegate.field.required ? " *" : ""); color: Colors.overSurface; wrapMode: Text.Wrap }
                Text { Layout.fillWidth: true; visible: !!fieldDelegate.field.description; text: fieldDelegate.field.description || ""; color: Colors.overSurfaceVariant; wrapMode: Text.Wrap }
                TextField {
                    Layout.fillWidth: true
                    visible: ["string", "number", "integer"].indexOf(fieldDelegate.field.type) >= 0 && (!fieldDelegate.field.options || fieldDelegate.field.custom)
                    placeholderText: fieldDelegate.field.placeholder || ""
                    text: fieldDelegate.field.default !== undefined ? String(fieldDelegate.field.default) : ""
                    onTextEdited: {
                        let type = fieldDelegate.field.type;
                        root.setValue(fieldDelegate.field.key, (type === "number" || type === "integer") && text !== "" ? Number(text) : text);
                    }
                }
                ComboBox {
                    Layout.fillWidth: true
                    visible: fieldDelegate.field.type === "string" && !!fieldDelegate.field.options
                    model: fieldDelegate.field.options || []
                    textRole: "label"
                    currentIndex: (fieldDelegate.field.options || []).findIndex(option => option.value === fieldDelegate.field.default)
                    displayText: currentIndex < 0 ? "Select an answer" : currentText
                    onActivated: index => root.setValue(fieldDelegate.field.key, model[index].value)
                }
                CheckBox {
                    visible: fieldDelegate.field.type === "boolean"
                    text: "Yes"
                    checked: !!fieldDelegate.field.default
                    onToggled: root.setValue(fieldDelegate.field.key, checked)
                }
                ColumnLayout {
                    visible: fieldDelegate.field.type === "multiselect"
                    Repeater {
                        model: fieldDelegate.field.options || []
                        CheckBox {
                            required property var modelData
                            text: modelData.label
                            checked: (fieldDelegate.field.default || []).indexOf(modelData.value) >= 0
                            onToggled: {
                                let selected = (root.values[fieldDelegate.field.key] || []).slice();
                                selected = selected.filter(x => x !== modelData.value);
                                if (checked) selected.push(modelData.value);
                                root.setValue(fieldDelegate.field.key, selected);
                            }
                        }
                    }
                }
                TextField {
                    Layout.fillWidth: true
                    visible: fieldDelegate.field.type === "multiselect" && !!fieldDelegate.field.custom
                    placeholderText: "Other answers, separated by commas"
                    property var customValues: []
                    onTextEdited: {
                        let existing = (root.values[fieldDelegate.field.key] || []).filter(x => customValues.indexOf(x) < 0);
                        customValues = text.split(",").map(x => x.trim()).filter(x => x);
                        root.setValue(fieldDelegate.field.key, existing.concat(customValues));
                    }
                }
                Button {
                    visible: fieldDelegate.field.type === "external"
                    text: "Open " + (fieldDelegate.field.title || "link")
                    onClicked: Qt.openUrlExternally(fieldDelegate.field.url)
                }
            }
        }
        Button { text: "Submit answer"; onClicked: root.submit() }
    }
}
