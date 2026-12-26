"""A receiver for the log sharing tests, on 127.0.0.1, which answers as logs.kaydenpmd.net does.

python3 receiver.py <port> <folder> <status,status,...>

Each POST gets the next status in the list, and 204 once the list is used up. Each body is saved as
<folder>/<n>.txt with its status and headers in <n>.headers.txt, so the tests can compare what was sent.
A POST to a path that starts with /slow/ is answered after 10 s, so the tests can stop a try while it
waits for the answer. The receiver answers one request at a time, so that test comes last. A POST to a
path that starts with /moved/ is answered 307, with the same path without /moved/ as its Location, and
isn't saved, so the tests can check that a try doesn't follow a redirect.
"""
import http.server
import os
import sys
import time

port, folder, statuses = int(sys.argv[1]), sys.argv[2], [int(s) for s in sys.argv[3].split(",") if s]
os.makedirs(folder, exist_ok=True)
count = 0


class Handler(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        global count
        length = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(length)
        if self.path.startswith("/moved/"):
            self.send_response(307)
            self.send_header("Location", f"http://{self.headers['Host']}{self.path[len('/moved'):]}")
            self.send_header("Content-Length", "0")
            self.end_headers()
            return
        count += 1
        status = statuses.pop(0) if statuses else 204
        with open(os.path.join(folder, f"{count}.txt"), "wb") as f:
            f.write(body)
        with open(os.path.join(folder, f"{count}.headers.txt"), "w", encoding="utf-8") as f:
            f.write(f"status {status}\npath {self.path}\n{self.headers}")
        if self.path.startswith("/slow/"):
            time.sleep(10)
        self.send_response(status)
        self.send_header("Content-Length", "0")
        self.end_headers()

    def log_message(self, format, *args):
        print("receiver:", format % args, flush=True)


http.server.HTTPServer(("127.0.0.1", port), Handler).serve_forever()
