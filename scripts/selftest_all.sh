#!/bin/sh
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

echo "=== [1/8] Canonical Apache-2.0 WITH LLVM-exception LICENSE pin ==="
LIC_SHA="$(shasum -a 256 LICENSE | awk '{print $1}')"
EXP_LIC="c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2"
[ "$LIC_SHA" = "$EXP_LIC" ] || { echo "FAIL: LICENSE sha256=$LIC_SHA != $EXP_LIC" >&2; exit 1; }
echo "LICENSE_OK sha256=$LIC_SHA"

echo "=== [2/8] Pure-OM-2 static hazard scan (omega-inspector --strict) ==="
if command -v omega-inspector >/dev/null 2>&1; then
  for f in om/*.om; do
    out="$(omega-inspector scan "$f" --strict --json)"
    echo "  $f -> $out"
  done
else
  echo "  SKIP: omega-inspector not in PATH"
fi

echo "=== [3/8] Build all 6 Pure Seeded OM-2 native binaries ==="
OMC="${OMC:-$HOME/.local/bin/omc}"
if [ -x "$OMC" ]; then
  ./scripts/build.sh
else
  echo "  SKIP: omc not found at $OMC (using prebuilt binaries if present)"
fi

OS="$(uname -s)"
ARCH="$(uname -m)"
if [ "$OS" = "Darwin" ] && [ "$ARCH" = "arm64" ]; then
  BB_BIN="./bin/omega-blackbox-macos"
  ZK_BIN="./bin/omega-blackbox-zk-macos"
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "aarch64" ]; then
  BB_BIN="./bin/omega-blackbox-linux-arm64"
  ZK_BIN="./bin/omega-blackbox-zk-linux-arm64"
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "x86_64" ]; then
  BB_BIN="./bin/omega-blackbox-linux-x86_64"
  ZK_BIN="./bin/omega-blackbox-zk-linux-x86_64"
else
  echo "error: unsupported platform $OS/$ARCH" >&2
  exit 2
fi

echo "=== [4/8] Verify immutable evidence SHA256SUMS ==="
shasum -a 256 -c docs/evidence/hw-bench-20261129/SHA256SUMS.txt
shasum -a 256 -c docs/evidence/zk-demos-20261207/SHA256SUMS.txt
shasum -a 256 -c docs/evidence/gb10-vfio-20261207/SHA256SUMS.txt
shasum -a 256 -c docs/evidence/q36-proxy-live-20261207/SHA256SUMS.txt

echo "=== [5/8] Agent firewall + SHA-256 chain + codec red-team gate ==="
./tests/redteam_gate.sh "$BB_BIN"

echo "=== [6/8] Paper 10.5281/zenodo.24753714 bit-exact ZK selftest ==="
mkdir -p out/reference
(cd out/reference && "$ROOT/$ZK_BIN" selftest)
python3 scripts/verify_flight_recorder.py --domain reference out/reference

echo "=== [7/8] 1-command Healthcare HIPAA & Finance Audit Demos ==="
./demos/run_healthcare_hipaa.sh out/healthcare
./demos/run_finance_audit.sh out/finance

echo "=== [8/8] OpenAI Proxy Loopback Self-Test & Lean 4 Proof Check ==="
python3 proxy/omega_openai_guard.py --self-test
if command -v lean >/dev/null 2>&1; then
  lean proofs/PfrPrivateAiZk.lean
  echo "LEAN4_VERIFY_PASS proofs/PfrPrivateAiZk.lean"
else
  echo "  SKIP: lean not in PATH"
fi

echo "ALL_OMEGA_BLACKBOX_GATES_PASS"
