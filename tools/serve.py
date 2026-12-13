#!/usr/bin/env python3
"""Serve web/ for local development with caching turned off.

The studio page is several ES modules that import each other. A normal static
server lets the browser cache them, and after an edit it can mix old and new
files, which stops the whole page from loading. This server tells the browser
never to cache, so a plain reload always gets the latest files.

    python3 tools/serve.py            # http://localhost:8000/studio/
    python3 tools/serve.py 8080       # another port
"""
import http.server
import socketserver
import sys
from functools import partial
from pathlib import Path

WEB = Path(__file__).resolve().parent.parent / "web"


class NoCache(http.server.SimpleHTTPRequestHandler):
    extensions_map = {
        **http.server.SimpleHTTPRequestHandler.extensions_map,
        ".js": "text/javascript",
        ".mjs": "text/javascript",
        ".wasm": "application/wasm",
    }

    def end_headers(self):
        self.send_header("Cache-Control", "no-store, must-revalidate")
        self.send_header("Expires", "0")
        super().end_headers()

    def send_head(self):
        # Drop conditional-request headers so the browser never gets a 304.
        for h in ("If-Modified-Since", "If-None-Match"):
            if h in self.headers:
                del self.headers[h]
        return super().send_head()


class Server(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True
    allow_reuse_address = True


def main():
    port = int(sys.argv[1]) if len(sys.argv) > 1 else 8000
    handler = partial(NoCache, directory=str(WEB))
    with Server(("127.0.0.1", port), handler) as httpd:
        print(f"Serving {WEB} with no caching at http://localhost:{port}/studio/  (Ctrl+C to stop)")
        try:
            httpd.serve_forever()
        except KeyboardInterrupt:
            print()


if __name__ == "__main__":
    main()
