"""回應三家供應商串流格式的本機替身伺服器，只聽 127.0.0.1 的隨機連接埠。

模型名稱的格式是「<情境>.<序號>」：情境決定回應的內容，序號讓每次呼叫的紀錄分得開。
"""

import json
import os
import select
import socket
import struct
import threading
import time
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

from scenarios import PROVIDERS, SCENARIOS, fake_key

GATE_TIMEOUT = 30
PIECE = 7  # 刻意把內容切成小塊，多位元組的字會被切在兩塊之間


class MockServer(ThreadingHTTPServer):
    daemon_threads = True
    request_queue_size = 64

    def __init__(self):
        super().__init__(("127.0.0.1", 0), Handler)
        self.records = {}
        self.gates = {}
        self.lock = threading.Lock()
        threading.Thread(target=self.serve_forever, daemon=True).start()

    @property
    def address(self):
        return f"http://127.0.0.1:{self.server_port}"

    def gate(self, model):
        with self.lock:
            return self.gates.setdefault(model, threading.Event())

    def handle_error(self, request, client_address):
        pass  # 使用端中斷連線是預期的情境，結果記在 records


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *arguments):
        pass

    def do_POST(self):
        raw_body = self.rfile.read(int(self.headers.get("content-length", 0)))
        body = json.loads(raw_body)
        model = body["model"]
        url = self.headers.get("X-Verify-Original-URL", "")
        provider = next((name for name, value in PROVIDERS.items() if value["url"] == url), None)
        record = {
            "model": model, "provider": provider, "url": url, "body": body,
            "headers": {name.lower(): value for name, value in self.headers.items()},
            "disconnected": False, "gateTimedOut": False,
        }
        with self.server.lock:
            self.server.records.setdefault(model, []).append(record)
        scenario = model.rsplit(".", 1)[0]
        if provider is None or scenario not in SCENARIOS:
            self.send_plain({"status": 404, "headers": {}, "body": "unknown provider or scenario"})
            return
        credential = "accessToken" if fake_key(provider, "accessToken") in str(record["headers"]) else "apiKey"
        response = SCENARIOS[scenario]["respond"](provider, model, fake_key(provider, credential))
        if isinstance(response, dict):
            self.send_plain(response)
        else:
            self.send_stream(response, model, record)

    def send_plain(self, response):
        body = response["body"].encode()
        self.send_response(response["status"])
        for name, value in response["headers"].items():
            self.send_header(name, value)
        self.send_header("content-type", "application/json")
        self.send_header("content-length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def send_stream(self, steps, model, record):
        self.send_response(200)
        self.send_header("content-type", "text/event-stream")
        self.send_header("transfer-encoding", "chunked")
        self.end_headers()
        self.close_connection = True
        try:
            for kind, content in steps:
                if kind == "sse":
                    self.send_pieces(content)
                elif kind == "pause":
                    time.sleep(content)
                elif kind == "gate":
                    record["gateTimedOut"] = not self.server.gate(model).wait(GATE_TIMEOUT)
                elif kind == "hold":
                    self.hold(content, record)
                    return
                elif kind == "abort":
                    # 以 RST 中斷，不送出 chunked 的結尾
                    self.connection.setsockopt(socket.SOL_SOCKET, socket.SO_LINGER, struct.pack("ii", 1, 0))
                    os.close(self.connection.detach())
                    return
            self.wfile.write(b"0\r\n\r\n")
        except OSError:
            record["disconnected"] = True

    def send_pieces(self, content):
        data = content.encode()
        for start in range(0, len(data), PIECE):
            piece = data[start:start + PIECE]
            self.wfile.write(b"%x\r\n%s\r\n" % (len(piece), piece))

    def hold(self, content, record):
        """連線保持開著，content 有值時每 0.1 秒送一次，直到使用端中斷。"""
        deadline = time.monotonic() + GATE_TIMEOUT
        while time.monotonic() < deadline:
            readable, _, _ = select.select([self.connection], [], [], 0.1)
            if readable and not self.connection.recv(1):
                record["disconnected"] = True
                return
            if content:
                self.send_pieces(content)
