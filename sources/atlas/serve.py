"""Local only. Run this file alongside the client directory."""

import webbrowser
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import ClassVar


class Client(SimpleHTTPRequestHandler):
    extensions_map: ClassVar = {
        **SimpleHTTPRequestHandler.extensions_map,
        ".mjs": "text/javascript",
        ".js": "text/javascript",
        ".wasm": "application/wasm",
    }

    def list_directory(self, path):
        self.send_error(404)


if __name__ == "__main__":
    root = Path(__file__).resolve().parent / "client"
    if not (root / "index.html").exists():
        raise SystemExit("请先解压整个目录，并将本文件与 client 文件夹放在一起。")
    handler = partial(Client, directory=str(root))
    with ThreadingHTTPServer(("127.0.0.1", 8719), handler) as server:
        url = "http://127.0.0.1:8719/"
        print(f"浏览器访问 {url}   保持窗口开启，按 Ctrl+C 退出。", flush=True)
        webbrowser.open(url)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
