#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
OMC="${OMC:-$HOME/.local/bin/omc}"
[ -x "$OMC" ] || { echo "error: omc not found at $OMC" >&2; exit 2; }

mkdir -p bin

UNITS="om/sha2.om om/bb_state.om om/bb_fmt.om om/bb_pq.om om/bb_policy.om om/bb_codec.om om/bb_chain.om om/bb_main.om"

# 1. Native Apple Silicon macOS Mach-O
{ printf 'target a64macos\nom2\n'; cat $UNITS; } | "$OMC" > bin/omega-blackbox-macos.tmp
chmod +x bin/omega-blackbox-macos.tmp
codesign --force --sign - bin/omega-blackbox-macos.tmp 2>/dev/null || true
mv -f bin/omega-blackbox-macos.tmp bin/omega-blackbox-macos

# 2. Static Linux AArch64 ELF (DGX Spark / Raspberry Pi 5 / ARM64 cloud)
{ printf 'om2\n'; cat $UNITS; } | "$OMC" > bin/omega-blackbox-linux-arm64.tmp
chmod +x bin/omega-blackbox-linux-arm64.tmp
mv -f bin/omega-blackbox-linux-arm64.tmp bin/omega-blackbox-linux-arm64

# 3. Static Linux x86_64 ELF (Cloud VMs / WSL 2)
{ printf 'target x86linux\nom2\n'; cat $UNITS; } | "$OMC" > bin/omega-blackbox-linux-x86_64.tmp
chmod +x bin/omega-blackbox-linux-x86_64.tmp
mv -f bin/omega-blackbox-linux-x86_64.tmp bin/omega-blackbox-linux-x86_64

echo "Built pure seeded OM-2 binaries (zero C, zero libc, zero OpenSSL, zero npm/pip):"
for b in bin/omega-blackbox-macos bin/omega-blackbox-linux-arm64 bin/omega-blackbox-linux-x86_64; do
  sz=$(wc -c < "$b" | tr -d ' ')
  sha=$(shasum -a 256 "$b" | awk '{print $1}')
  kind=$(file -b "$b")
  printf "  %-34s %7s bytes  sha256=%s  (%s)\n" "$b" "$sz" "$sha" "$kind"
done
