pragma ComponentBehavior: Bound

import Quickshell
import Quickshell.Io

SocketServer {
    id: root

    path: Quickshell.env("XDG_RUNTIME_DIR") + "/localsend-qs.sock"
    property Socket client
    property var snapshot: ({})
    readonly property string status: client?.connected ? snapshot.status ?? "offline" : "closed"

    onActiveStatusChanged: {
        if (!active && client) client.connected = false;
    }

    function send(action: string): void {
        if (!client?.connected) {
            if (action === "open")
                Quickshell.execDetached(["localsend"]);
            return;
        }
        client.write(JSON.stringify({action, id: snapshot.id}) + "\n");
        client.flush();
    }

    handler: Socket {
        id: peer
        parser: SplitParser {
            onRead: line => {
                const data = JSON.parse(line);
                root.client = peer;
                root.snapshot = data;
            }
        }
    }
}
