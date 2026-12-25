# Serves versions of apps.kaydenpmd.net on 127.0.0.1 for the lab.   python3 serve.py LOG PORT=VERSION[:slow] ...
# With :slow a slide takes 4 seconds. Files keep the live site's caching headers, because a slide needs the stylesheet at hand.
# The files are in variants/VERSION. An app's page is at /ammy, or at /app/ammy in a version from before that changed. The site's pages get lab.js, which tells this server what the page does. variants/column is a page of the lab's own.
import http.server, os, re, socketserver, sys, threading, time

HERE = os.path.dirname(os.path.abspath(__file__))
LOG = open(sys.argv[1], 'a', encoding='utf-8', buffering=1)


def note(port, text):
    LOG.write('%.3f %s %s\n' % (time.time(), port, text))


class Handler(http.server.SimpleHTTPRequestHandler):
    protocol_version = 'HTTP/1.1'

    def send(self, status, kind='text/plain', body=b'', keep=False):
        self.send_response(status)
        self.send_header('Content-Type', kind)
        self.send_header('Content-Length', str(len(body)))
        self.send_header('Cache-Control', 'public, max-age=14400, must-revalidate' if keep else 'public, max-age=0, must-revalidate')
        self.end_headers()
        self.wfile.write(body)

    def do_POST(self):
        note(self.server.server_port, self.rfile.read(int(self.headers.get('Content-Length') or 0)).decode('utf-8', 'replace'))
        self.send(200)

    def do_GET(self):
        path = self.path.split('?', 1)[0]
        name = path.lstrip('/') or 'index.html'
        if re.fullmatch(r'/(app/)?\w+/version-history', path):
            name = 'version-history.html'
        elif re.fullmatch(r'/(app/)?(ammy|albums|nuzzle|issun)', path):
            name = 'app.html'
        file = os.path.join(HERE, name) if name == 'lab.js' else os.path.join(HERE, 'variants', self.server.version, name)
        if not os.path.isfile(file):
            return self.send(404)
        body = open(file, 'rb').read()
        if name.endswith('.json'):
            body = body.replace(b'https://apps.kaydenpmd.net/', b'http://127.0.0.1:%d/' % self.server.server_port)
        if name.endswith('.html') and self.server.version != 'column':
            slow = b'<style>.sliding .app-container::before, .sliding .main-column, .last-page { animation-duration: 4s !important; } .gallery { transition-duration: 4s !important; }</style>' if self.server.slow else b''
            body = body.replace(b'<head>', b'<head><script src="/lab.js"></script>' + slow, 1)
        kind = self.guess_type(name)
        self.send(200, kind + ('; charset=utf-8' if kind.startswith('text/') or kind.endswith(('javascript', 'json')) else ''), body, not name.endswith(('.html', '.json', 'lab.js')))

    def log_message(self, form, *a):
        pass


class Server(http.server.ThreadingHTTPServer):
    daemon_threads = True

    def server_bind(self):
        # HTTPServer also looks up the host's name here, which never came back on the runner once.
        socketserver.TCPServer.server_bind(self)
        self.server_name, self.server_port = self.server_address[:2]


for arg in sys.argv[2:]:
    port, version = arg.split('=')
    server = Server(('127.0.0.1', int(port)), Handler)
    server.version, _, slow = version.partition(':')
    server.slow = bool(slow)
    threading.Thread(target=server.serve_forever).start()
