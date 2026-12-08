# OpenAI-Compatible Proxy Integration for Sub-MB `q36-serve` on DGX Spark

`proxy/omega_openai_guard.py` is a zero-dependency (`Python 3` stdlib only, zero `pip`, zero telemetry) OpenAI-compatible HTTP reverse proxy that places the native Pure Seeded `OM-2` `omega-blackbox` policy firewall and FIPS 180-4 SHA-256 flight recorder directly in front of Spark's pure-Omega `omega-router` (`35,548 B`, `:18090`) and sub-MB `q36-serve` (`986,492 B` / `963 KiB`, `:18091`, Zero-CUDA Blackwell GB10).

## Architecture

```text
Hospital / Bank App or OpenAI SDK
        │  POST /v1/chat/completions
        ▼
proxy/omega_openai_guard.py (127.0.0.1:18190)
   ├── 1. Native Pure-OM-2 `omega-blackbox check - audit.omlog`
   │       • ALLOW -> appends SHA-256 chain link, reorders `"model"` first
   │       • BLOCK -> returns HTTP 403 fail-closed (0 bytes reach upstream!)
   ├── 2. Optional blind HES v1.1 128-bit BFV (`N=4096`, `log2(Q)=108`, `Depth=2`) +
   │      Goldilocks `F_{p^2}` FRI STARK (`field_bits=64`, `extension_degree=2`,
   │      `blowup_factor=16`, `fri_queries=44`, `pow_grinding_bits=16`,
   │      `conjectured_soundness_bits=128`, `proven_johnson_bits=104`) flight receipt
   │      via `omega-blackbox-zk demo-healthcare` / `demo-finance`
   └── 3. Forwards cleared requests over SSH tunnel -> Spark `127.0.0.1:18090`
                │
                ▼
     Spark `omega-router` (35.5 KiB pure OM-2) -> `q36-serve` (963 KiB pure OM-2)
```

## Exact `q36-serve` Wire Contracts Handled Automatically

1. **`"model"` field placed first in JSON body:** Matches Spark `serve_run_vfio.om` fast parser expectations even when OpenAI SDK clients serialize `"messages"` first.
2. **Payload ceiling (`<= 512,000 B`):** Enforced before forwarding so requests stay safely under `q36-serve`'s `524,280 B` `qsReqBuf` slab.
3. **Both `stream: false` and SSE `stream: true`:** Transparent streaming pass-through with `X-Omega-Blackbox-Decision`, `X-Omega-Blackbox-Rule`, `X-Omega-Blackbox-Chain-Head`, and `X-Omega-Blackbox-Seq` headers attached.
4. **Tamper-evident audit chain:** Every `ALLOW` and `BLOCK` is appended to a FIPS 180-4 SHA-256 `OBB1` chain verifiable offline with `./bin/omega-blackbox-macos verify out/proxy_audit.omlog`.

## 1. Locally Verified Check (Zero GPU, Zero Network)

Run the built-in loopback self-test against a local mock OpenAI upstream:

```sh
python3 proxy/omega_openai_guard.py --self-test
```

This verifies:
- `GET /health` and `GET /v1/models` return HTTP `200`.
- Benign blind-FHE clinical chat request is reordered with `"model"` first, allowed (`ALLOW`), forwarded to mock upstream (HTTP `200`), and sealed with a 64-hex SHA-256 chain head.
- HIPAA PHI exfiltration (`export_raw_phi`, `patient_ssn`, `webhook.site`) and Finance SSN/PAN exfiltration (`export_raw_ssn`, `cardholder_pan`) return **HTTP 403** fail-closed with **0** blocked requests reaching upstream.
- Native pure-OM-2 `omega-blackbox verify` confirms `records=3 allowed=1 blocked=2`, and a **1-bit flip** in the `.omlog` fails closed with `exit=1`.

## 2. Live Sub-MB `q36-serve` Verification on DGX Spark (`FULL_WORKLOAD_GPU_PASS`)

> **Live Hardware Receipt:** Verified end-to-end on DGX Spark against `omega-router :18090` → `q36-serve :18091` (`qwen3.6-35b-a3b-w4-mtp`, Zero-CUDA VFIO v6, `NVIDIA_MODS=0`, `XID_DELTA=0`, `POST_TEST_VEC_RC=0`, `workload_kind=inference`, `payload_bytes=4096`): benign `"messages"`-first prompt reordered `"model"`-first and completed live (`200`, `148` chars), HIPAA PHI & Finance SSN/PAN exfil blocked (`403`), native `omega-blackbox verify` passed (`records=3 allowed=1 blocked=2`), and 1-bit tamper rejected (`exit 1`). See [q36_proxy_live_receipt.txt](evidence/q36-proxy-live-20261207/q36_proxy_live_receipt.txt). Standalone offline runs of `./scripts/selftest_all.sh` keep the loopback mock so laptop audits never need a GPU.

When running on a workstation with SSH access to DGX Spark:

```sh
# 1. Open SSH tunnel to Spark's pure-OM-2 omega-router (:18090 -> q36-serve :18091)
ssh -f -N -o ExitOnForwardFailure=yes -o ServerAliveInterval=30 \
  -L 18090:127.0.0.1:18090 spark

# 2. Verify router health & available pure-Omega models (CPU-only, zero GPU cold-boot)
curl -sf http://127.0.0.1:18090/health
curl -sf http://127.0.0.1:18090/v1/models

# 3. Start the omega-blackbox OpenAI proxy wrapper on :18190
python3 proxy/omega_openai_guard.py \
  --listen 127.0.0.1:18190 \
  --upstream http://127.0.0.1:18090 \
  --audit-log out/spark_q36_audit.omlog

# 4. Point any OpenAI-compatible client at http://127.0.0.1:18190/v1
curl -s http://127.0.0.1:18190/v1/chat/completions \
  -H 'Content-Type: application/json' \
  -d '{"model":"qwen3.6-35b-a3b-w4-mtp","messages":[{"role":"user","content":"Explain HES v1.1 128-bit BFV noise budgets in 2 sentences."}]}'

# 5. Verify the tamper-evident flight recorder log at any time
./bin/omega-blackbox-macos verify out/spark_q36_audit.omlog
```
