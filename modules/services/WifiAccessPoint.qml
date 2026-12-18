import QtQuick
import qs.modules.services

QtObject {
    id: root

    property var lastIpcObject: ({})
    
    property bool active: lastIpcObject.active ?? false
    property int strength: lastIpcObject.strength ?? 0
    property int frequency: lastIpcObject.frequency ?? 0
    property string ssid: lastIpcObject.ssid ?? ""
    property string bssid: lastIpcObject.bssid ?? ""
    property string security: lastIpcObject.security ?? ""
    
    property bool askingPassword: false
    
    readonly property bool isSecure: security.length > 0 && security !== "--"
    readonly property bool is5GHz: frequency > 4900
    readonly property bool isSaved: (NetworkService.savedNetworks || []).includes(ssid)
    readonly property int channel: {
        if (frequency >= 2412 && frequency <= 2484) {
            return frequency === 2484 ? 14 : Math.round((frequency - 2407) / 5);
        } else if (frequency >= 5000 && frequency <= 5900) {
            return Math.round((frequency - 5000) / 5);
        }
        return 0;
    }
    readonly property string bandString: is5GHz ? "5 GHz" : (frequency > 0 ? "2.4 GHz" : "")
}
