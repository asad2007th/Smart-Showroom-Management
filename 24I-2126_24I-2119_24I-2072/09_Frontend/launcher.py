import json
import socket
from http.client import HTTPException
from urllib.request import urlopen
import webbrowser

from werkzeug.serving import make_server

HOST = "127.0.0.1"
APP_ID = "aurel-showroom"


def port_in_use(port):
    with socket.socket() as probe:
        probe.settimeout(0.4)
        return probe.connect_ex((HOST, port)) == 0


def is_showroom(url):
    try:
        with urlopen(url + "api/health", timeout=1) as response:
            return json.load(response).get("application") == APP_ID
    except (OSError, HTTPException, ValueError, AttributeError):
        return False


def open_browser(url):
    try:
        if webbrowser.open(url, new=2):
            return
    except webbrowser.Error:
        pass
    print(f"Open this address in your browser: {url}", flush=True)


def open_showroom(app, port):
    url = f"http://{HOST}:{port}/"
    busy = port_in_use(port)
    if busy and is_showroom(url):
        print(f"Showroom already running at {url}", flush=True)
        open_browser(url)
        return

    # Let Windows assign an available port if another service is running.
    server = make_server(HOST, 0 if busy else port, app, threaded=True)
    url = f"http://{HOST}:{server.server_port}/"
    print(f"Aurel Motor Group is running at {url}", flush=True)
    print("Keep this window open while using the app. Press Ctrl+C to stop it.", flush=True)
    try:
        open_browser(url)
        server.serve_forever()
    finally:
        server.server_close()
