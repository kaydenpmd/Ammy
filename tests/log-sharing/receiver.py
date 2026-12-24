"""A receiver for the log sharing tests, on 127.0.0.1, which answers as logs.kaydenpmd.net does.

python3 receiver.py <port> <folder> <status,status,...>

Each POST gets the next status in the list, and 204 once the list is used up. Each body is saved as
<folder>/<n>.txt with its status and headers in <n>.headers.txt, so the tests can compare what was sent.
A POST to a path that starts with /slow/ is saved at once and answered 204 after 10 s, without taking a
status from the list, so the tests can stop a try while it waits for the answer.
"""
import http.server
import os
import sys
import threading
import time

port, folder, statuses = int(sys.argv[1]), sys.argv[2], [int(s) for s in sys.argv[3].split(",") if s]
os.makedirs(folder, exist_ok=True)
count = 0
lock = threading.Lock()


class Handler(http.server.BaseHTTPRequestHandler):
    def do_POST(self):
        global count
        length = int(self.headers.get("Content-Length") or 0)
        body = self.rfile.read(length)
        slow = self.path.startswith("/slow/")
        with lock:
            count += 1
            n = count
            status = 204 if slow or not statuses else statuses.pop(0)
        with open(os.path.join(folder, f"{n}.txt"), "wb") as f:
            f.write(body)
        with open(os.path.join(folder, f"{n}.headers.txt"), "w", encoding="utf-8") as f:
            f.write(f"status {status}\npath {self.path}\n{self.headers}")
        if slow:
            time.sleep(10)
        try:
            self.send_response(status)
            self.send_header("Content-Length", "0")
            self.end_headers()
        except (BrokenPipeError, ConnectionResetError):
            print(f"receiver: the client left before the answer to POST {n}", flush=True)

    def log_message(self, format, *args):
        print("receiver:", format % args, flush=True)


# Threads, so that a slow answer doesn't hold up the requests after it.
http.server.ThreadingHTTPServer(("127.0.0.1", port), Handler).serve_forever()
