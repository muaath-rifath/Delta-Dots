pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

Singleton {
    id: root

    property string baseUrl: ""
    property string authPassword: ""
    property string connectionError: "Connecting to OpenCode…"
    property string actionError: ""
    property bool connected: false
    property bool sending: false
    property bool changingSession: false
    property int sessionsGeneration: 0
    property var sessions: []
    property bool sessionsLoading: false
    property var openTabIds: []
    readonly property var openTabs: openTabIds.map(id => sessions.find(s => s.id === id)).filter(s => s)
    property string currentSessionId: ""
    property string currentWorkspace: Quickshell.env("HOME")
    property string currentBranch: ""
    property var availableModels: []
    property var modelFavorites: []
    readonly property var favoriteModels: modelFavorites.map(f => availableModels.find(m => m.providerID === f.providerID && m.id === f.modelID)).filter(m => m)
    property var availableAgents: []
    property var workspaces: []
    property string currentModel: ""
    property var currentModelRef: null
    property var sidebarPreferences: ({})
    property bool preferencesLoaded: false
    property string currentAgent: ""
    property var currentMessages: []
    property var permissions: []
    property var forms: []
    property var activeSessions: ({})
    readonly property bool isExecuting: !!activeSessions[currentSessionId]
    property var drafts: ({})
    property var attachments: ({})
    property int historyGeneration: 0
    property bool refreshInFlight: false
    property bool historyLoading: false
    property bool initialized: false
    property bool streamConnected: false
    property var liveText: ({})

    FileView {
        id: preferencesFile
        path: Quickshell.statePath("opencode-sidebar.json")
        blockLoading: true
        printErrors: false
        atomicWrites: true
        onSaveFailed: error => {
            root.actionError = "Could not save sidebar preferences: " + error;
        }
    }
    FileView {
        id: serviceConfig
        path: Quickshell.env("HOME") + "/.config/opencode/service.json"
        watchChanges: true
        onLoaded: {
            try { root.authPassword = JSON.parse(text()).password || ""; }
            catch (e) { root.connectionError = "Cannot read OpenCode service credentials: " + e; }
        }
    }
    FileView {
        id: modelState
        path: (Quickshell.env("XDG_STATE_HOME") || (Quickshell.env("HOME") + "/.local/state")) + "/opencode/model.json"
        watchChanges: true
        onLoaded: {
            try {
                let state = JSON.parse(text());
                root.modelFavorites = Array.isArray(state.favorite) ? state.favorite : [];
            } catch (e) {
                root.modelFavorites = [];
                console.warn("OpenCode favorites could not be read:", e);
            }
        }
    }
    Process {
        id: discover
        command: ["opencode", "service", "status"]
        stdout: StdioCollector { id: discoverOutput }
        stderr: StdioCollector { id: discoverError }
        onExited: (code, status) => {
            let url = discoverOutput.text.trim();
            if (code !== 0 || !/^http:\/\/127\.0\.0\.1:\d+$/.test(url)) {
                root.connected = false;
                root.connectionError = "OpenCode background service is stopped or unavailable. Start it or reconnect.";
                return;
            }
            root.baseUrl = url;
            root.refreshAll();
        }
    }
    Process {
        id: startService
        command: ["opencode", "service", "start"]
        stderr: StdioCollector { id: startError }
        onExited: (code, status) => {
            if (code !== 0) root.connectionError = "Could not start OpenCode: " + startError.text.trim();
            else root.reconnect();
        }
    }
    Process {
        id: eventStream
        command: ["python3", Quickshell.shellDir + "/scripts/opencode_events.py", root.baseUrl]
        stdout: SplitParser {
            onRead: data => {
                try { root.handleEvent(JSON.parse(data)); } catch (e) { console.warn("OpenCode event parse error:", e); }
            }
        }
        onExited: {
            root.streamConnected = false;
            if (root.connected) streamRestart.restart();
        }
    }
    onConnectedChanged: {
        if (connected && baseUrl) eventStream.running = true;
        else { streamRestart.stop(); eventStream.running = false; }
    }
    Timer { id: streamRestart; interval: 2000; onTriggered: { if (root.connected) eventStream.running = true; } }
    Timer { id: eventRefresh; interval: 350; repeat: false; onTriggered: root.refreshCurrent() }
    Timer {
        interval: 2000
        running: root.connected
        repeat: true
        onTriggered: root.refreshCurrent()
    }
    function loadPreferences() {
        try {
            let raw = preferencesFile.text();
            sidebarPreferences = raw ? JSON.parse(raw) : {};
            if (!sidebarPreferences || typeof sidebarPreferences !== "object") sidebarPreferences = {};
        } catch (e) {
            sidebarPreferences = {};
            console.warn("OpenCode sidebar preferences could not be read:", e);
        }
        if (typeof sidebarPreferences.workspace === "string" && sidebarPreferences.workspace.startsWith("/"))
            currentWorkspace = sidebarPreferences.workspace;
        if (sidebarPreferences.model && sidebarPreferences.model.id && sidebarPreferences.model.providerID) {
            currentModelRef = sidebarPreferences.model;
            currentModel = currentModelRef.providerID + "/" + currentModelRef.id;
        }
        if (typeof sidebarPreferences.agent === "string") currentAgent = sidebarPreferences.agent;
        preferencesLoaded = true;
    }
    function savePreferences() {
        if (!preferencesLoaded) return;
        let state = {
            sessionId: currentSessionId,
            workspace: currentWorkspace,
            model: currentModelRef,
            agent: currentAgent
        };
        sidebarPreferences = state;
        preferencesFile.setText(JSON.stringify(state));
    }
    function reconnect() {
        connectionError = "Connecting to OpenCode…";
        serviceConfig.reload();
        if (!discover.running) discover.running = true;
    }
    function start() {
        connectionError = "Starting OpenCode background service…";
        if (!startService.running) startService.running = true;
    }
    function apiRequest(method, endpoint, body, callback, quiet) {
        if (!baseUrl) {
            let error = "OpenCode service is not connected. Reconnect or start it.";
            if (!quiet) actionError = error;
            if (callback) callback(error, null);
            return;
        }
        let xhr = new XMLHttpRequest();
        xhr.open(method, baseUrl + endpoint);
        if (authPassword) xhr.setRequestHeader("Authorization", "Basic " + Qt.btoa(Array.from("opencode:" + authPassword).map(c => c.charCodeAt(0))));
        if (body !== null && body !== undefined) xhr.setRequestHeader("Content-Type", "application/json");
        xhr.onreadystatechange = function() {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            if (xhr.status >= 200 && xhr.status < 300) {
                let data = null;
                try { if (xhr.responseText) data = JSON.parse(xhr.responseText); }
                catch (e) { if (callback) callback("Invalid OpenCode response: " + e, null); return; }
                if (callback) callback(null, data);
            } else {
                let error = xhr.status === 0 ? "Cannot reach the OpenCode service." :
                    xhr.status === 401 || xhr.status === 403 ? "OpenCode authentication failed. Check the background service credentials and reconnect." :
                    "OpenCode request failed (HTTP " + xhr.status + "): " + xhr.responseText.slice(0, 500);
                if (!quiet) root.actionError = error;
                if (callback) callback(error, null);
            }
        };
        xhr.send(body === null || body === undefined ? null : JSON.stringify(body));
    }
    function locationQuery(path) {
        return "?location%5Bdirectory%5D=" + encodeURIComponent(path || currentWorkspace);
    }
    function refreshAll() {
        apiRequest("GET", "/api/info", null, function(err) {
            if (err) { root.connected = false; root.connectionError = err; return; }
            root.connected = true; root.connectionError = ""; root.actionError = "";
            root.fetchSessions(); root.fetchProjects(); root.fetchContext(); root.refreshCurrent();
        }, true);
    }
    function fetchSessions() {
        sessionsLoading = true;
        let collected = [], generation = ++sessionsGeneration;
        function page(cursor) {
            apiRequest("GET", "/api/session?" + (cursor ? "cursor=" + encodeURIComponent(cursor) : "limit=100"), null, function(err, resp) {
                if (generation !== root.sessionsGeneration) return;
                if (err) { root.sessionsLoading = false; root.connectionError = err; root.connected = false; return; }
                collected = collected.concat(resp.data || []);
                if (resp.cursor && resp.cursor.next) page(resp.cursor.next);
                else {
                    root.sessionsLoading = false;
                    root.sessions = collected;
                    if (root.currentSessionId && !collected.some(s => s.id === root.currentSessionId)) {
                        root.closeTab(root.currentSessionId);
                        if (!root.currentSessionId && collected.length) root.selectSession(collected[0].id);
                    }
                    if (!root.initialized) {
                        root.initialized = true;
                        let remembered = root.sidebarPreferences.sessionId;
                        if (remembered && collected.some(s => s.id === remembered)) root.selectSession(remembered);
                        else if (!root.preferencesLoaded || !Object.keys(root.sidebarPreferences).length) {
                            if (collected.length) root.selectSession(collected[0].id);
                        }
                    }
                }
            }, true);
        }
        page("");
    }
    function fetchProjects() {
        apiRequest("GET", "/api/project", null, function(err, resp) {
            if (!err) {
                let paths = [];
                (resp || []).forEach(p => { if (p.canonical && paths.indexOf(p.canonical) < 0) paths.push(p.canonical); });
                root.sessions.forEach(s => { let d = s.location && s.location.directory; if (d && paths.indexOf(d) < 0) paths.push(d); });
                root.workspaces = paths;
            }
        }, true);
    }
    function fetchContext() {
        let dir = currentWorkspace;
        apiRequest("GET", "/api/model" + locationQuery(dir), null, function(err, resp) {
            if (!err && dir === root.currentWorkspace) root.availableModels = (resp.data || []).filter(m => m.enabled !== false).map(m => ({ label: m.providerID + "/" + m.id, name: m.name || m.id.split("/").pop(), id: m.id, providerID: m.providerID }));
        }, true);
        apiRequest("GET", "/api/agent" + locationQuery(dir), null, function(err, resp) {
            if (!err && dir === root.currentWorkspace) root.availableAgents = (resp.data || []).filter(a => !a.hidden && a.mode !== "subagent").map(a => ({ id: a.id, name: a.name || a.id }));
        }, true);
        apiRequest("GET", "/api/vcs" + locationQuery(dir), null, function(err, resp) {
            if (dir === root.currentWorkspace) root.currentBranch = !err && resp.data && resp.data.branch ? (resp.data.branch.current || "") : "";
        }, true);
    }
    function selectSession(id) {
        let session = sessions.find(s => s.id === id);
        if (!session) return;
        if (openTabIds.indexOf(id) < 0) openTabIds = openTabIds.concat([id]);
        currentSessionId = id;
        currentWorkspace = session.location.directory;
        currentModelRef = session.model || null;
        currentModel = currentModelRef ? currentModelRef.providerID + "/" + currentModelRef.id : "";
        currentAgent = session.agent || "";
        savePreferences();
        currentMessages = []; permissions = []; forms = []; actionError = "";
        historyGeneration++; historyLoading = false; liveText = ({});
        fetchContext(); refreshCurrent();
    }
    function closeTab(id) {
        openTabIds = openTabIds.filter(x => x !== id);
        if (currentSessionId === id) {
            if (openTabIds.length) selectSession(openTabIds[openTabIds.length - 1]);
            else { currentSessionId = ""; currentMessages = []; permissions = []; forms = []; historyGeneration++; historyLoading = false; liveText = ({}); savePreferences(); }
        }
    }
    function createSession(directory) {
        let body = { location: { directory: directory || currentWorkspace } };
        // OpenCode stores model and agent per session; carry the active choices into the new one.
        if (currentModelRef && currentModelRef.id && currentModelRef.providerID) body.model = Object.assign({}, currentModelRef);
        if (currentAgent) body.agent = currentAgent;
        apiRequest("POST", "/api/session", body, function(err, resp) {
            if (err || !resp || !resp.data) return;
            root.sessionsGeneration++;
            root.sessionsLoading = false;
            root.sessions = [resp.data].concat(root.sessions.filter(s => s.id !== resp.data.id));
            root.selectSession(resp.data.id);
        });
    }
    function deleteSession(id) {
        apiRequest("DELETE", "/api/session/" + encodeURIComponent(id), null, function(err) {
            if (err) return;
            root.sessionsGeneration++;
            root.sessionsLoading = false;
            root.closeTab(id); root.sessions = root.sessions.filter(s => s.id !== id);
        });
    }
    function fetchMessages(id) {
        if (historyLoading) return;
        historyLoading = true;
        let generation = historyGeneration, collected = [];
        function page(cursor) {
            apiRequest("GET", "/api/session/" + encodeURIComponent(id) + "/message?" + (cursor ? "cursor=" + encodeURIComponent(cursor) : "limit=100"), null, function(err, resp) {
                if (generation !== root.historyGeneration || id !== root.currentSessionId) return;
                if (err) { root.historyLoading = false; root.actionError = err; return; }
                collected = collected.concat(resp.data || []);
                if (resp.cursor && resp.cursor.next) page(resp.cursor.next);
                else {
                    root.historyLoading = false;
                    let result = collected.reverse();
                    if (JSON.stringify(root.currentMessages) !== JSON.stringify(result)) root.currentMessages = result;
                }
            }, true);
        }
        page("");
    }
    function refreshCurrent() {
        if (!connected || refreshInFlight) return;
        refreshInFlight = true;
        apiRequest("GET", "/api/session/active", null, function(err, resp) {
            root.refreshInFlight = false;
            if (err) { root.connected = false; root.connectionError = err; return; }
            root.activeSessions = resp.data || {};
        }, true);
        let id = currentSessionId;
        if (!id) return;
        fetchMessages(id);
        apiRequest("GET", "/api/session/" + encodeURIComponent(id), null, function(err, resp) {
            if (err || !resp || !resp.data || id !== root.currentSessionId || root.changingSession) return;
            let session = resp.data;
            let directory = session.location.directory;
            if (directory !== root.currentWorkspace) { root.currentWorkspace = directory; root.fetchContext(); }
            let nextModel = session.model || null;
            let nextAgent = session.agent || "";
            let changed = directory !== root.sidebarPreferences.workspace || JSON.stringify(nextModel) !== JSON.stringify(root.currentModelRef) || nextAgent !== root.currentAgent;
            root.currentModelRef = nextModel;
            root.currentModel = nextModel ? nextModel.providerID + "/" + nextModel.id : "";
            root.currentAgent = nextAgent;
            if (changed) root.savePreferences();
        }, true);
        apiRequest("GET", "/api/session/" + encodeURIComponent(id) + "/permission", null, function(err, resp) {
            if (!err && id === root.currentSessionId) { let data = resp.data || []; if (JSON.stringify(data) !== JSON.stringify(root.permissions)) root.permissions = data; }
        }, true);
        apiRequest("GET", "/api/session/" + encodeURIComponent(id) + "/form", null, function(err, resp) {
            if (!err && id === root.currentSessionId) { let data = resp.data || []; if (JSON.stringify(data) !== JSON.stringify(root.forms)) root.forms = data; }
        }, true);
    }
    function handleEvent(event) {
        if (event.type === "sidebar.stream.connected") {
            streamConnected = true;
            liveText = ({});
            refreshCurrent();
            fetchSessions();
            return;
        }
        if (event.type === "sidebar.stream.disconnected") { streamConnected = false; return; }
        let data = event.data || {};
        if (event.type === "session.deleted") { fetchSessions(); return; }
        if (data.sessionID !== currentSessionId) return;
        if (event.type === "session.text.started") {
            let next = Object.assign({}, liveText);
            next[data.assistantMessageID] = "";
            liveText = next;
        } else if (event.type === "session.text.delta") {
            let next = Object.assign({}, liveText);
            next[data.assistantMessageID] = (next[data.assistantMessageID] || "") + data.delta;
            liveText = next;
        } else if (event.type === "session.text.ended") {
            let next = Object.assign({}, liveText);
            next[data.assistantMessageID] = data.text;
            liveText = next;
        }
        if (event.type !== "session.text.delta" && event.type !== "session.reasoning.delta") eventRefresh.restart();
    }
    function setModel(label) {
        let model = availableModels.find(m => m.label === label), id = currentSessionId;
        if (!model || !id) return;
        changingSession = true;
        apiRequest("POST", "/api/session/" + encodeURIComponent(id) + "/model", { model: { id: model.id, providerID: model.providerID } }, function(err) {
            root.changingSession = false;
            if (!err) {
                if (id === root.currentSessionId) {
                    root.currentModelRef = { id: model.id, providerID: model.providerID };
                    root.currentModel = label;
                    root.savePreferences();
                }
                root.fetchSessions();
            }
        });
    }
    function setAgent(agent) {
        let id = currentSessionId;
        if (!id) return;
        changingSession = true;
        apiRequest("POST", "/api/session/" + encodeURIComponent(id) + "/agent", { agent: agent }, function(err) {
            root.changingSession = false;
            if (!err) {
                if (id === root.currentSessionId) { root.currentAgent = agent; root.savePreferences(); }
                root.fetchSessions();
            }
        });
    }
    function sendPrompt(text, files, callback) {
        let id = currentSessionId;
        if (!id || sending || changingSession || (!text.trim() && !files.length)) return;
        sending = true; actionError = "";
        apiRequest("POST", "/api/session/" + encodeURIComponent(id) + "/prompt", { text: text, files: files }, function(err) {
            root.sending = false;
            if (!err) { root.refreshCurrent(); root.fetchSessions(); }
            if (callback) callback(err, id);
        });
    }
    function abortTurn() {
        let id = currentSessionId;
        if (!id) return;
        apiRequest("POST", "/api/session/" + encodeURIComponent(id) + "/interrupt", null, function(err) { if (!err) root.refreshCurrent(); });
    }
    function replyPermission(request, decision) {
        apiRequest("POST", "/api/session/" + encodeURIComponent(request.sessionID) + "/permission/" + encodeURIComponent(request.id) + "/reply", { decision: decision }, function(err) { if (!err) root.refreshCurrent(); });
    }
    function replyForm(form, answer) {
        apiRequest("POST", "/api/session/" + encodeURIComponent(form.sessionID) + "/form/" + encodeURIComponent(form.id) + "/reply", { answer: answer }, function(err) { if (!err) root.refreshCurrent(); });
    }
    Component.onCompleted: {
        loadPreferences();
        Qt.callLater(reconnect);
    }
}
