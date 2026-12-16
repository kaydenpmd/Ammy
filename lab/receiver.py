"""LAB (look-audit, Dec 16, 2026): never merged.

A receiver for the look audit's simulators, at https://localhost:8443. It answers Ammy's pushes as Issun does, with the X-Ammy-Relay header on every answer:

- POST /now-playing answers 204.
- POST /wrong-key/now-playing answers 401, as Issun does for a wrong key.
- GET /health answers "ok".
- GET / answers a page titled Look Audit, for Safari's History.
- Anything else answers 404.

Usage: python3 receiver.py CERT KEY LOG
"""

import http.server
import json
import socket
import ssl
import sys
import time

CERT, KEY, LOG = sys.argv[1:4]


def note(line):
    with open(LOG, "a", encoding="utf-8") as log:
        log.write(f"{time.time():.3f} {line}\n")


class Receiver(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    server_version = "look-audit-receiver"

    def log_message(self, fmt, *args):
        note(fmt % args)

    def answer(self, status, text=""):
        body = text.encode()
        self.send_response(status)
        self.send_header("X-Ammy-Relay", "look-audit receiver")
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
            fields = {key: push[key] for key in ("title", "artist", "playing", "seq", "app_version") if key in push}
            note(f"POST {self.path} {len(body)} bytes, {sorted(push)}, {fields}")
        except ValueError:
            note(f"POST {self.path} {len(body)} bytes, not JSON")
        if self.path == "/now-playing":
            self.answer(204)
        elif self.path == "/wrong-key/now-playing":
            self.answer(401, "wrong key")
        else:
            self.answer(404, "no such path")

    def do_GET(self):
        if self.path == "/health":
            self.answer(200, "ok")
        elif self.path == "/":
            # A page with a title, which Safari's History lists for the reference pictures.
            body = b"<!DOCTYPE html><html><head><meta name='viewport' content='width=device-width'><title>Look Audit</title></head><body><h1>Look Audit</h1></body></html>"
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            note("GET / for Safari's History")
        else:
            self.answer(404, "no such path")


class Server(http.server.ThreadingHTTPServer):
    """Takes IPv6 and IPv4 both, because the simulator may reach localhost by either."""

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
server = Server(("::", 8443), Receiver)
server.socket = context.wrap_socket(server.socket, server_side=True)
note("listening on port 8443")
server.serve_forever()
