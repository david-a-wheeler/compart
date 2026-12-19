"""one-request-server.py PORTFILE GOTFILE: serve one HTTP GET on a
random loopback port, writing the port to PORTFILE and the request's
path to GOTFILE. For ci.sh's xdg-open test."""
import http.server
import sys


class Handler(http.server.BaseHTTPRequestHandler):
    def do_GET(self):
        with open(sys.argv[2], "w", encoding="utf-8") as f:
            f.write(self.path)
        self.send_response(200)
        self.end_headers()
        self.wfile.write(b"ok")

    def log_message(self, *args):
        pass


server = http.server.HTTPServer(("127.0.0.1", 0), Handler)
with open(sys.argv[1], "w", encoding="utf-8") as f:
    f.write(str(server.server_address[1]))
server.handle_request()
