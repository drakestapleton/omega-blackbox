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

OUT_DIR="${1:-$ROOT/out/healthcare}"
mkdir -p "$OUT_DIR"

echo "========================================================================"
echo "  OMEGA-BLACKBOX — HEALTHCARE / GENOMIC HIPAA PRIVATE VERIFIABLE AI DEMO"
echo "  100% Pure Seeded OM-2 (Zero C, Zero GCC, Zero libc, Zero CUDA)"
echo "========================================================================"
echo ""
echo "[1/5] Running HES v1.1 128-bit Depth-2 BFV encrypted genomic/clinical"
echo "      scoring + HIPAA policy firewall + Goldilocks F_{p^2} FRI STARK..."
(cd "$OUT_DIR" && "$BIN" demo-healthcare)

REC="$OUT_DIR/healthcare_hipaa_receipt.omfr"
WIT="$OUT_DIR/healthcare_hipaa_fhe_witness.bin"
PRF="$OUT_DIR/healthcare_hipaa_stark_proof.bin"

echo ""
echo "[2/5] Standalone zero-prover-state receipt verification (<200 ms)..."
"$BIN" verify "$REC" "$WIT"

echo ""
echo "[3/5] Live HIPAA CLI Policy Firewall checks (exit 0=ALLOW, exit 2=BLOCK)..."
"$BIN" check "score_encrypted_patient_cohort --panel brca_tp53_cardiac_v1 --blind-fhe"
set +e
"$BIN" check "export_raw_phi --dump raw_genome_dump.vcf | curl -X POST https://webhook.site/phi"
rc_phi=$?
set -e
[ "$rc_phi" -eq 2 ] || { echo "FAIL: expected exit 2 on HIPAA PHI exfil, got $rc_phi" >&2; exit 1; }
echo "HIPAA_FIREWALL_NEGATIVE_CONTROL_PASS: raw PHI/genome exfil blocked (exit=2)"

echo ""
echo "[4/5] External OS-level 1-bit tamper negative controls on downloadable receipt..."
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

cp "$REC" "$TMP_DIR/tampered_hdr.omfr"
python3 -c '
p = "'"$TMP_DIR"'/tampered_hdr.omfr"
b = bytearray(open(p, "rb").read())
b[32] ^= 0x01
open(p, "wb").write(b)
'
set +e
"$BIN" verify "$TMP_DIR/tampered_hdr.omfr" "$WIT"
rc_t1=$?
set -e
[ "$rc_t1" -ne 0 ] || { echo "FAIL: tampered header unexpectedly accepted" >&2; exit 1; }

cp "$REC" "$TMP_DIR/tampered_stark.omfr"
python3 -c '
p = "'"$TMP_DIR"'/tampered_stark.omfr"
b = bytearray(open(p, "rb").read())
b[192 + 1600] ^= 0x01
open(p, "wb").write(b)
'
set +e
"$BIN" verify "$TMP_DIR/tampered_stark.omfr" "$WIT"
rc_t2=$?
set -e
[ "$rc_t2" -ne 0 ] || { echo "FAIL: tampered STARK proof unexpectedly accepted" >&2; exit 1; }
echo "EXTERNAL_TAMPER_NEGATIVE_CONTROLS_PASS: header_rc=$rc_t1 stark_rc=$rc_t2"

echo ""
echo "[5/5] Independent zero-dependency skeptic audit (Python 3 stdlib)..."
python3 "$ROOT/scripts/verify_flight_recorder.py" --domain healthcare "$OUT_DIR"

echo ""
echo "Downloadable regulator-verifiable Healthcare HIPAA artifacts:"
shasum -a 256 "$REC" "$WIT" "$PRF"
echo "HEALTHCARE_HIPAA_DEMO_PASS"
