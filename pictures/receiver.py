"""A receiver for the listing pictures' simulators (listing-pictures.yml). It answers Ammy's pushes as a receiver does, at the address the pictures show, https://example.com/now-playing, which the runner's /etc/hosts sends here:

- POST /now-playing answers 204.
- GET /health answers "ok".
- Anything else answers 404.

From the look audit's receiver of Dec 16, 2026, on the look-audit branch.

While pictures/demo_clock.sh has the runner's clock at April 1, 2026, a new connection gets DEMO_CERT, a certificate valid then (pictures/receiver_certs.sh), and otherwise CERT.

Usage: python3 receiver.py CERT KEY LOG PORT [DEMO_CERT DEMO_KEY]
"""

import calendar
import http.server
import json
import socket
import ssl
import sys
import time

CERT, KEY, LOG, PORT = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4])
DEMO_CERT, DEMO_KEY = (sys.argv[5], sys.argv[6]) if len(sys.argv) > 6 else (None, None)
# The clock is before this only while demo_clock.sh has moved it.
DEMO_UNTIL = calendar.timegm((2026, 6, 1, 0, 0, 0))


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
            fields = {key: push[key] for key in ("title", "artist", "explicit", "playing", "seq", "app_version") if key in push}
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
if DEMO_CERT:
    demo = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    demo.load_cert_chain(DEMO_CERT, DEMO_KEY)

    def pick(connection, name, _):
        if time.time() < DEMO_UNTIL:
            connection.context = demo
            note(f"handshake for {name} with the certificate for April 1, 2026")

    context.sni_callback = pick
server = Server(("::", PORT), Receiver)
server.socket = context.wrap_socket(server.socket, server_side=True)
note(f"listening on port {PORT}")
server.serve_forever()
