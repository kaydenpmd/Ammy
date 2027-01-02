"""A receiver for the listing pictures' simulators (listing-pictures.yml). It answers Ammy's pushes as a receiver does, at the address the pictures show, https://issun-mac.example-tailnet.ts.net/now-playing, which the runner's /etc/hosts sends here:

- POST /now-playing answers 204, and says that it's Issun on DEVICE, as Issun does.
- GET /health answers "ok".
- Anything else answers 404.

From the look audit's receiver of Dec 16, 2026, on the look-audit branch.

Usage: python3 receiver.py CERT KEY LOG PORT DEVICE
"""

import http.server
import json
import socket
import ssl
import sys
import time
import urllib.parse

CERT, KEY, LOG, PORT, DEVICE = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4]), sys.argv[5]


def note(line):
    with open(LOG, "a", encoding="utf-8") as log:
        log.write(f"{time.time():.3f} {line}\n")


class Receiver(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    server_version = "listing-pictures-receiver"

    def log_message(self, fmt, *args):
        note(fmt % args)

    def answer(self, status, text=""):
        body = text.encode()
        self.send_response(status)
        self.send_header("X-Ammy-Relay", "issun listing-pictures")
        self.send_header("X-Relay-Device-Name", urllib.parse.quote(DEVICE, safe=""))
        self.send_header("Content-Length", str(len(body)))
        if body:
            self.send_header("Content-Type", "text/plain; charset=utf-8")
        self.end_headers()
        if body:
            self.wfile.write(body)

    def do_POST(self):
        body = self.rfile.read(int(self.headers.get("Content-Length") or 0))
        try:
            push = json.loads(body)
            fields = {key: push[key] for key in ("title", "artist", "explicit", "playing", "seq", "app_version", "device_name") if key in push}
            note(f"POST {self.path} {len(body)} bytes, {sorted(push)}, {fields}")
        except ValueError:
            note(f"POST {self.path} {len(body)} bytes, not JSON")
        if self.path == "/now-playing":
            self.answer(204)
        else:
            self.answer(404, "no such path")

    def do_GET(self):
        if self.path == "/health":
            self.answer(200, "ok")
        else:
            self.answer(404, "no such path")


class Server(http.server.ThreadingHTTPServer):
    """Takes IPv6 and IPv4 both, because the simulator may reach the address by either."""

    address_family = socket.AF_INET6

    def server_bind(self):
        self.socket.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_V6ONLY, 0)
        super().server_bind()

    def get_request(self):
        # The TLS handshake happens here. A client that refuses the certificate shows up as an error here and nowhere else.
        try:
            return super().get_request()
        except OSError as error:
            note(f"a connection failed before its request: {error}")
            raise


context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
context.load_cert_chain(CERT, KEY)
server = Server(("::", PORT), Receiver)
server.socket = context.wrap_socket(server.socket, server_side=True)
note(f"listening on port {PORT}")
server.serve_forever()
