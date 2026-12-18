#!/usr/bin/env python3
"""Forward the managed OpenCode service's SSE events as newline-delimited JSON.

The service password is read from its private config, never passed in argv.
Reconnects are signalled so the UI can reconcile the volatile stream with REST.
"""
import base64
import json
import http.client
import os
import sys
import time
import urllib.error
import urllib.request


def emit(value):
    print(json.dumps(value, separators=(",", ":")), flush=True)


def main():
    base_url = sys.argv[1]
    while True:
        try:
            config_path = os.path.expanduser("~/.config/opencode/service.json")
            try:
                with open(config_path, encoding="utf-8") as config:
                    password = json.load(config).get("password", "")
            except FileNotFoundError:
                password = ""
            headers = {"Accept": "text/event-stream"}
            if password:
                token = base64.b64encode(("opencode:" + password).encode()).decode()
                headers["Authorization"] = "Basic " + token
            request = urllib.request.Request(base_url + "/api/event", headers=headers)
            with urllib.request.urlopen(request, timeout=90) as response:
                emit({"type": "sidebar.stream.connected"})
                data = []
                for raw in response:
                    line = raw.decode("utf-8").rstrip("\r\n")
                    if not line:
                        if data:
                            try:
                                emit(json.loads("\n".join(data)))
                            except json.JSONDecodeError:
                                pass
                            data = []
                    elif line.startswith("data:"):
                        data.append(line[5:].lstrip())
        except (OSError, ValueError, UnicodeError, http.client.HTTPException, urllib.error.URLError) as error:
            emit({"type": "sidebar.stream.disconnected", "error": str(error)})
        time.sleep(2)


if __name__ == "__main__":
    main()
