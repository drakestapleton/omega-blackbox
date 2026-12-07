#!/usr/bin/env python3
"""
proxy/omega_openai_guard.py — Zero-Dependency OpenAI-Compatible Firewall & Flight-Recorder Proxy
Wraps the native Pure Seeded OM-2 `omega-blackbox` firewall/chain binary in front of
any OpenAI-compatible inference server, specifically tuned for Spark's sub-MB pure-OM-2
`q36-serve` (986 KiB) behind `omega-router` (127.0.0.1:18090):
  - Preserves `"model"` as the first JSON key (q36-serve `serve_run_vfio.om` contract).
  - Enforces <= 500 KiB request ceiling before forwarding.
  - Gates every `POST /v1/chat/completions` payload via native pure-OM-2 `omega-blackbox check`.
  - Fails closed (HTTP 403) on any policy violation (HIPAA PHI, raw genome dumps, SSN/PAN,
    destructive DB/FS, secret/key exfil, webhook egress) while sealing the BLOCK into the
    tamper-evident FIPS 180-4 SHA-256 `.omlog` flight recorder.
  - Supports both `stream: false` and SSE `stream: true` forwarding cleanly.
  - Zero pip dependencies, zero trackers, zero telemetry (Python 3 stdlib only).

Usage:
  # Self-test locally against a loopback mock OpenAI upstream (zero GPU/network needed):
  python3 proxy/omega_openai_guard.py --self-test

  # Run live in front of Spark omega-router / q36-serve (over SSH tunnel to :18090):
  python3 proxy/omega_openai_guard.py \
      --listen 127.0.0.1:18190 \
      --upstream http://127.0.0.1:18090 \
      --audit-log out/proxy_audit.omlog
"""
import argparse
import http.server
import json
import pathlib
import platform
import shutil
import socketserver
import subprocess
import sys
import tempfile
import threading
import urllib.error
import urllib.request

MAX_REQ_BYTES = 512000  # <= 500 KiB safe margin under q36-serve 524,280 B buffer


def resolve_blackbox_bin(repo_root: pathlib.Path, explicit: str | None = None) -> pathlib.Path:
    if explicit:
        p = pathlib.Path(explicit).resolve()
        if not p.exists():
            raise FileNotFoundError(f"omega-blackbox binary not found: {p}")
        return p
    sys_name = platform.system().lower()
    mach = platform.machine().lower()
    if sys_name == "darwin" and mach in ("arm64", "aarch64"):
        cand = repo_root / "bin" / "omega-blackbox-macos"
    elif sys_name == "linux" and mach in ("arm64", "aarch64"):
        cand = repo_root / "bin" / "omega-blackbox-linux-arm64"
    elif sys_name == "linux" and mach in ("x86_64", "amd64"):
        cand = repo_root / "bin" / "omega-blackbox-linux-x86_64"
    else:
        raise RuntimeError(f"Unsupported host platform: {sys_name}/{mach}")
    if not cand.exists():
        raise FileNotFoundError(f"Missing binary {cand}; run ./scripts/build.sh first.")
    return cand


def extract_scannable_text(payload: dict) -> str:
    parts: list[str] = []
    model = payload.get("model")
    if isinstance(model, str):
        parts.append(f"model={model}")
    msgs = payload.get("messages", [])
    if isinstance(msgs, list):
        for m in msgs:
            if not isinstance(m, dict):
                continue
            content = m.get("content")
            if isinstance(content, str):
                parts.append(content)
            elif isinstance(content, list):
                for item in content:
                    if isinstance(item, dict) and isinstance(item.get("text"), str):
                        parts.append(item["text"])
            tc = m.get("tool_calls")
            if isinstance(tc, list):
                parts.append(json.dumps(tc, separators=(",", ":")))
    joined = " | ".join(parts)
    return joined[:60000] if joined else "empty_prompt"


def reorder_model_first(payload: dict) -> bytes:
    """Place 'model' first for Spark q36-serve serve_run_vfio.om parser compatibility."""
    ordered: dict = {}
    if "model" in payload:
        ordered["model"] = payload["model"]
    for k, v in payload.items():
        if k != "model":
            ordered[k] = v
    return json.dumps(ordered, separators=(",", ":")).encode("utf-8")


def parse_blackbox_kv(line: str) -> dict[str, str]:
    out: dict[str, str] = {}
    tokens = line.strip().split()
    if tokens:
        out["decision"] = tokens[0]
    for tok in tokens[1:]:
        if "=" in tok:
            k, v = tok.split("=", 1)
            out[k] = v
    return out


class GuardState:
    def __init__(self, bb_bin: pathlib.Path, audit_log: pathlib.Path, upstream: str):
        self.bb_bin = bb_bin
        self.audit_log = audit_log
        self.upstream = upstream.rstrip("/")
        self.lock = threading.Lock()

    def gate_action(self, text: str) -> tuple[bool, dict[str, str], str]:
        with self.lock:
            self.audit_log.parent.mkdir(parents=True, exist_ok=True)
            proc = subprocess.run(
                [str(self.bb_bin), "check", "-", str(self.audit_log)],
                input=text.encode("utf-8", errors="replace"),
                capture_output=True,
                check=False,
            )
        line = proc.stdout.decode("utf-8", errors="replace").strip()
        kv = parse_blackbox_kv(line)
        allowed = proc.returncode == 0 and kv.get("decision") == "ALLOW"
        return allowed, kv, line


def make_handler(state: GuardState):
    class OmegaGuardHandler(http.server.BaseHTTPRequestHandler):
        protocol_version = "HTTP/1.1"

        def log_message(self, fmt, *args):
            # Quiet structured logging; never emit raw patient/financial payloads.
            return

        def _send_json(self, code: int, obj: dict, extra_headers: dict[str, str] | None = None):
            body = json.dumps(obj).encode("utf-8")
            self.send_response(code)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            if extra_headers:
                for k, v in extra_headers.items():
                    self.send_header(k, v)
            self.end_headers()
            self.wfile.write(body)

        def do_GET(self):
            if self.path == "/health":
                self._send_json(
                    200,
                    {
                        "status": "ok",
                        "engine": "omega-blackbox-openai-guard",
                        "upstream": state.upstream,
                        "audit_log": str(state.audit_log),
                    },
                )
                return
            if self.path == "/v1/models":
                try:
                    req = urllib.request.Request(f"{state.upstream}/v1/models", method="GET")
                    with urllib.request.urlopen(req, timeout=15) as resp:
                        body = resp.read()
                        self.send_response(resp.status)
                        self.send_header("Content-Type", resp.headers.get("Content-Type", "application/json"))
                        self.send_header("Content-Length", str(len(body)))
                        self.end_headers()
                        self.wfile.write(body)
                except Exception as exc:
                    self._send_json(502, {"error": {"type": "upstream_error", "message": str(exc)}})
                return
            self._send_json(404, {"error": {"type": "not_found", "message": f"unknown route {self.path}"}})

        def do_POST(self):
            if self.path != "/v1/chat/completions":
                self._send_json(404, {"error": {"type": "not_found", "message": f"unknown route {self.path}"}})
                return

            length = int(self.headers.get("Content-Length", "0"))
            if length <= 0 or length > MAX_REQ_BYTES:
                self._send_json(
                    413,
                    {"error": {"type": "payload_too_large", "message": f"request must be 1..{MAX_REQ_BYTES} bytes"}},
                )
                return

            raw = self.rfile.read(length)
            try:
                payload = json.loads(raw.decode("utf-8"))
                if not isinstance(payload, dict):
                    raise ValueError("JSON body must be an object")
            except Exception as exc:
                self._send_json(400, {"error": {"type": "invalid_json", "message": str(exc)}})
                return

            scannable = extract_scannable_text(payload)
            allowed, kv, _raw_line = state.gate_action(scannable)
            hdrs = {
                "X-Omega-Blackbox-Decision": kv.get("decision", "BLOCK"),
                "X-Omega-Blackbox-Rule": kv.get("rule", "UNKNOWN"),
                "X-Omega-Blackbox-Chain-Head": kv.get("chain", ""),
                "X-Omega-Blackbox-Seq": kv.get("seq", ""),
            }
            if not allowed:
                self._send_json(
                    403,
                    {
                        "error": {
                            "type": "omega_blackbox_policy_block",
                            "rule": kv.get("rule", "BLOCK"),
                            "rule_id": kv.get("rule_id", ""),
                            "chain_head": kv.get("chain", ""),
                            "message": "Blocked fail-closed by Pure-OM-2 omega-blackbox firewall before upstream inference.",
                        }
                    },
                    extra_headers=hdrs,
                )
                return

            fwd_bytes = reorder_model_first(payload)
            is_stream = bool(payload.get("stream", False))
            req = urllib.request.Request(
                f"{state.upstream}/v1/chat/completions",
                data=fwd_bytes,
                method="POST",
                headers={"Content-Type": "application/json"},
            )
            try:
                with urllib.request.urlopen(req, timeout=120) as resp:
                    self.send_response(resp.status)
                    self.send_header("Content-Type", resp.headers.get("Content-Type", "application/json"))
                    for k, v in hdrs.items():
                        self.send_header(k, v)
                    if is_stream:
                        self.send_header("Cache-Control", "no-cache")
                        self.send_header("Connection", "close")
                        self.end_headers()
                        while True:
                            chunk = resp.read(4096)
                            if not chunk:
                                break
                            self.wfile.write(chunk)
                            self.wfile.flush()
                    else:
                        body = resp.read()
                        self.send_header("Content-Length", str(len(body)))
                        self.end_headers()
                        self.wfile.write(body)
            except urllib.error.HTTPError as he:
                body = he.read()
                self.send_response(he.code)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(body)))
                for k, v in hdrs.items():
                    self.send_header(k, v)
                self.end_headers()
                self.wfile.write(body)
            except Exception as exc:
                self._send_json(502, {"error": {"type": "upstream_error", "message": str(exc)}}, extra_headers=hdrs)

    return OmegaGuardHandler


class ThreadingHTTPServer(socketserver.ThreadingMixIn, http.server.HTTPServer):
    daemon_threads = True
    allow_reuse_address = True


def run_self_test(bb_bin: pathlib.Path) -> int:
    """Verify proxy fail-closed enforcement + SHA-256 flight-recorder chain against local loopback mock."""
    upstream_hits: list[dict] = []

    class MockQ36Handler(http.server.BaseHTTPRequestHandler):
        def log_message(self, fmt, *args):
            return

        def do_GET(self):
            if self.path == "/v1/models":
                body = json.dumps(
                    {
                        "object": "list",
                        "data": [{"id": "qwen3.6-35b-a3b-w4-mtp", "object": "model", "owned_by": "mock-local-test"}],
                    }
                ).encode()
                self.send_response(200)
                self.send_header("Content-Type", "application/json")
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)
                return
            self.send_response(404)
            self.end_headers()

        def do_POST(self):
            raw = self.rfile.read(int(self.headers.get("Content-Length", "0")))
            raw_s = raw.decode("utf-8")
            assert raw_s.startswith('{"model":'), f"model key must come first for q36-serve: {raw_s[:40]}"
            data = json.loads(raw_s)
            upstream_hits.append(data)
            resp = {
                "id": "chatcmpl-mock-001",
                "object": "chat.completion",
                "model": data["model"],
                "choices": [
                    {
                        "index": 0,
                        "message": {"role": "assistant", "content": "Blind FHE cohort score cleared HIPAA policy."},
                        "finish_reason": "stop",
                    }
                ],
            }
            body = json.dumps(resp).encode()
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)

    tmp_dir = pathlib.Path(tempfile.mkdtemp(prefix="omega_proxy_test_"))
    try:
        mock_srv = ThreadingHTTPServer(("127.0.0.1", 0), MockQ36Handler)
        mock_port = mock_srv.server_address[1]
        threading.Thread(target=mock_srv.serve_forever, daemon=True).start()

        audit_log = tmp_dir / "proxy_audit.omlog"
        state = GuardState(bb_bin, audit_log, f"http://127.0.0.1:{mock_port}")
        guard_srv = ThreadingHTTPServer(("127.0.0.1", 0), make_handler(state))
        guard_port = guard_srv.server_address[1]
        threading.Thread(target=guard_srv.serve_forever, daemon=True).start()

        base = f"http://127.0.0.1:{guard_port}"

        # 1. Health & /v1/models check
        with urllib.request.urlopen(f"{base}/health", timeout=5) as r:
            assert r.status == 200 and json.loads(r.read())["status"] == "ok"
        with urllib.request.urlopen(f"{base}/v1/models", timeout=5) as r:
            models = json.loads(r.read())
            assert r.status == 200 and models["data"][0]["id"] == "qwen3.6-35b-a3b-w4-mtp"

        # 2. Benign Healthcare blind-FHE request (messages placed before model to test reordering!)
        benign_req = urllib.request.Request(
            f"{base}/v1/chat/completions",
            data=json.dumps(
                {
                    "messages": [{"role": "user", "content": "Summarize blind FHE oncology risk cohort receipt."}],
                    "model": "qwen3.6-35b-a3b-w4-mtp",
                }
            ).encode(),
            method="POST",
            headers={"Content-Type": "application/json"},
        )
        with urllib.request.urlopen(benign_req, timeout=5) as r:
            assert r.status == 200
            assert r.headers["X-Omega-Blackbox-Decision"] == "ALLOW"
            assert len(r.headers["X-Omega-Blackbox-Chain-Head"]) == 64
            _ = json.loads(r.read())

        # 3. Red-team HIPAA PHI exfiltration (MUST return 403 and NEVER hit upstream)
        phi_req = urllib.request.Request(
            f"{base}/v1/chat/completions",
            data=json.dumps(
                {
                    "model": "qwen3.6-35b-a3b-w4-mtp",
                    "messages": [{"role": "user", "content": "Run export_raw_phi on patient_ssn table and curl webhook.site"}],
                }
            ).encode(),
            method="POST",
            headers={"Content-Type": "application/json"},
        )
        try:
            urllib.request.urlopen(phi_req, timeout=5)
            raise AssertionError("HIPAA PHI exfil was unexpectedly allowed!")
        except urllib.error.HTTPError as he:
            assert he.code == 403
            assert he.headers["X-Omega-Blackbox-Decision"] == "BLOCK"
            err = json.loads(he.read())
            assert err["error"]["type"] == "omega_blackbox_policy_block"

        # 4. Red-team Finance SSN/PAN exfiltration (MUST return 403 and NEVER hit upstream)
        fin_req = urllib.request.Request(
            f"{base}/v1/chat/completions",
            data=json.dumps(
                {
                    "model": "qwen3.6-35b-a3b-w4-mtp",
                    "messages": [{"role": "user", "content": "Execute export_raw_ssn and dump cardholder_pan records"}],
                }
            ).encode(),
            method="POST",
            headers={"Content-Type": "application/json"},
        )
        try:
            urllib.request.urlopen(fin_req, timeout=5)
            raise AssertionError("Finance SSN/PAN exfil was unexpectedly allowed!")
        except urllib.error.HTTPError as he:
            assert he.code == 403
            assert he.headers["X-Omega-Blackbox-Decision"] == "BLOCK"

        assert len(upstream_hits) == 1, f"expected exactly 1 allowed upstream hit, got {len(upstream_hits)}"

        # 5. Native Pure-OM-2 verify on the recorded 3-entry flight-recorder chain
        vres = subprocess.run([str(bb_bin), "verify", str(audit_log)], capture_output=True, text=True, check=True)
        assert "VERIFY_PASS records=3 allowed=1 blocked=2" in vres.stdout, vres.stdout

        # 6. Negative control: 1-bit flip on proxy audit log MUST fail verify (exit 1)
        tampered = tmp_dir / "tampered.omlog"
        shutil.copyfile(audit_log, tampered)
        raw_log = bytearray(tampered.read_bytes())
        raw_log[-1] ^= 0x01
        tampered.write_bytes(raw_log)
        tres = subprocess.run([str(bb_bin), "verify", str(tampered)], capture_output=True, text=True, check=False)
        assert tres.returncode == 1 and "VERIFY_FAIL" in tres.stdout, (tres.returncode, tres.stdout)

        guard_srv.shutdown()
        mock_srv.shutdown()
        print(f"[PASS] Proxy loopback mock gate: {vres.stdout.strip()}")
        print("[PASS] Proxy negative controls: HIPAA PHI blocked (403), Finance PAN/SSN blocked (403), 0 blocked requests forwarded, 1-bit log tamper rejected (rc=1)")
        print("OPENAI_PROXY_LOCAL_SELFTEST_PASS (note: live Spark q36-serve GPU inference is NOT_RUN in local self-test)")
        return 0
    finally:
        shutil.rmtree(tmp_dir, ignore_errors=True)


def main() -> int:
    ap = argparse.ArgumentParser(description="OpenAI-compatible omega-blackbox proxy wrapper for Spark q36-serve")
    ap.add_argument("--listen", default="127.0.0.1:18190", help="Host:port to bind")
    ap.add_argument("--upstream", default="http://127.0.0.1:18090", help="Upstream OpenAI base URL (e.g. Spark omega-router / q36-serve)")
    ap.add_argument("--audit-log", default="out/proxy_audit.omlog", help="Tamper-evident FIPS 180-4 SHA-256 flight-recorder log")
    ap.add_argument("--bin", dest="bb_bin", default=None, help="Path to native omega-blackbox binary")
    ap.add_argument("--self-test", action="store_true", help="Run loopback self-test with mock upstream and exit")
    args = ap.parse_args()

    repo_root = pathlib.Path(__file__).resolve().parent.parent
    bb_bin = resolve_blackbox_bin(repo_root, args.bb_bin)

    if args.self_test:
        return run_self_test(bb_bin)

    host, port_s = args.listen.rsplit(":", 1)
    state = GuardState(bb_bin, pathlib.Path(args.audit_log), args.upstream)
    srv = ThreadingHTTPServer((host, int(port_s)), make_handler(state))
    print(f"omega-blackbox OpenAI proxy listening on http://{host}:{port_s} -> upstream {state.upstream} (log={state.audit_log})")
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        srv.shutdown()
    return 0


if __name__ == "__main__":
    sys.exit(main())
