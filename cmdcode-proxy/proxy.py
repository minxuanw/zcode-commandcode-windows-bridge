#!/usr/bin/env python3
"""Command Code API 本地代理：修复 >64 字符工具名被严格上游 400 拒绝的问题。

背景：ZCode 的 MCP 工具名形如 mcp__plugin_<插件>_<服务>__<工具>，部分超过
OpenAI 规范的 64 字符上限。宽容的上游（subq）能容忍，严格的上游
（Muse Ember / Meta）对整个请求返回 400 "The provider rejected this request."。

做法：请求里把超长工具名替换为 tl_<md5前10> 短名转发；响应（含 SSE 流）里
把短名还原为原名。ZCode 与上游均无感知。映射持久化到 namemap.json 保证
跨请求/跨会话一致。

监听 127.0.0.1:8765，转发到 https://api.commandcode.ai（原样保留路径）。
"""

import hashlib
import json
import os
import sys
import urllib.request
import urllib.error
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

UPSTREAM = "https://api.commandcode.ai"
LISTEN_PORT = 8765
NAME_LIMIT = 64
MAP_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "namemap.json")


def load_map():
    if os.path.exists(MAP_PATH):
        return json.load(open(MAP_PATH, encoding="utf-8"))
    return {}


def save_map(m):
    json.dump(m, open(MAP_PATH, "w", encoding="utf-8"), ensure_ascii=False, indent=0)


NAME_MAP = load_map()  # 原始长名 -> 短名


def short_name(long_name: str) -> str:
    return "tl_" + hashlib.md5(long_name.encode()).hexdigest()[:10]


def ensure_short(long_name: str) -> str:
    if len(long_name) <= NAME_LIMIT:
        return long_name
    if long_name not in NAME_MAP:
        NAME_MAP[long_name] = short_name(long_name)
        save_map(NAME_MAP)
    return NAME_MAP[long_name]


def rewrite_request(body: bytes) -> bytes:
    obj = json.loads(body)
    changed = False
    for tool in obj.get("tools") or []:
        fn = tool.get("function") if isinstance(tool, dict) else None
        if not fn:
            continue
        name = fn.get("name", "")
        sn = ensure_short(name)
        if sn != name:
            fn["name"] = sn
            changed = True
    # 历史消息里的 tool_calls 也统一换成短名（跨会话一致性）
    for msg in obj.get("messages") or []:
        for tc in (msg.get("tool_calls") or []):
            fn = tc.get("function") if isinstance(tc, dict) else None
            if fn and fn.get("name") in NAME_MAP:
                fn["name"] = NAME_MAP[fn["name"]]
                changed = True
    # tool_choice 强制指定工具时同样改写
    tc = obj.get("tool_choice")
    if isinstance(tc, dict):
        fn = tc.get("function")
        if fn and fn.get("name") in NAME_MAP:
            fn["name"] = NAME_MAP[fn["name"]]
            changed = True
    return json.dumps(obj, ensure_ascii=False).encode("utf-8") if changed else body


def make_restore(request_body: bytes):
    """返回一个字节级还原器：把请求映射出的短名换回原名（供响应流使用）。"""
    obj = json.loads(request_body)
    pairs = []
    for tool in obj.get("tools") or []:
        fn = tool.get("function") if isinstance(tool, dict) else None
        if not fn:
            continue
        orig = fn.get("name", "")
        if len(orig) > NAME_LIMIT:
            pairs.append((NAME_MAP.get(orig, short_name(orig)).encode(), orig.encode()))
    if not pairs:
        return None
    pairs.sort(key=lambda p: -len(p[0]))  # 长的先替换，避免前缀覆盖

    def restore(data: bytes) -> bytes:
        for short, orig in pairs:
            data = data.replace(short, orig)
        return data

    return restore


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, fmt, *args):  # 安静模式
        pass

    def _forward(self, method: str):
        length = int(self.headers.get("Content-Length") or 0)
        req_body = self.rfile.read(length) if length else None

        is_chat = method == "POST" and self.path.rstrip("/").endswith("/chat/completions")
        restore = None
        if is_chat and req_body:
            try:
                restore = make_restore(req_body)
                req_body = rewrite_request(req_body)
            except Exception as e:
                sys.stderr.write(f"rewrite error: {e}\n")

        headers = {k: v for k, v in self.headers.items()
                   if k.lower() not in ("host", "accept-encoding", "content-length")}
        headers["Accept-Encoding"] = "identity"
        if req_body is not None:
            headers["Content-Length"] = str(len(req_body))

        upstream_req = urllib.request.Request(
            UPSTREAM + self.path, data=req_body if method != "GET" else None,
            headers=headers, method=method)
        try:
            resp = urllib.request.urlopen(upstream_req, timeout=600)
        except urllib.error.HTTPError as e:
            resp = e  # 4xx/5xx 原样转发状态码与错误体
        except Exception as e:
            body = json.dumps({"error": {"message": f"local proxy upstream error: {e}"}}).encode()
            self.send_response(502)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return

        self.send_response(resp.status if hasattr(resp, "status") else resp.code)
        for k, v in resp.headers.items():
            if k.lower() in ("transfer-encoding", "content-length", "connection",
                             "content-encoding"):
                continue
            self.send_header(k, v)
        self.send_header("Transfer-Encoding", "chunked")
        self.end_headers()

        def write_chunk(out: bytes):
            self.wfile.write(f"{len(out):x}\r\n".encode() + out + b"\r\n")
            self.wfile.flush()

        tail = b""
        while True:
            chunk = resp.read(4096)
            if not chunk:
                break
            if restore is not None:
                data = tail + chunk
                cut = data.rfind(b"\n")
                if cut == -1:
                    tail = data
                    continue
                out, tail = data[:cut + 1], data[cut + 1:]
                out = restore(out)
            else:
                out = chunk
            if out:
                write_chunk(out)
        if tail:
            write_chunk(restore(tail) if restore is not None else tail)
        self.wfile.write(b"0\r\n\r\n")

    def do_POST(self):
        self._forward("POST")

    def do_GET(self):
        self._forward("GET")


if __name__ == "__main__":
    port = int(sys.argv[1]) if len(sys.argv) > 1 else LISTEN_PORT
    server = ThreadingHTTPServer(("127.0.0.1", port), Handler)
    server.daemon_threads = True
    sys.stderr.write(f"cmdcode-proxy listening on 127.0.0.1:{port} -> {UPSTREAM}\n")
    server.serve_forever()
