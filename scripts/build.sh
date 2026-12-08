#!/bin/sh
set -eu

cd "$(dirname "$0")/.."
OMC="${OMC:-$HOME/.local/bin/omc}"
[ -x "$OMC" ] || { echo "error: omc not found at $OMC" >&2; exit 2; }

mkdir -p bin

UNITS="om/sha2.om om/bb_state.om om/bb_fmt.om om/bb_pq.om om/bb_policy.om om/bb_codec.om om/bb_chain.om om/bb_main.om"
HOST_OS="$(uname -s)"

BUILT=""

# 1. Static Linux AArch64 ELF (DGX Spark / Raspberry Pi 5 / ARM64 cloud)
{ printf 'om2\n'; cat $UNITS; } | "$OMC" > bin/omega-blackbox-linux-arm64.tmp
chmod +x bin/omega-blackbox-linux-arm64.tmp
mv -f bin/omega-blackbox-linux-arm64.tmp bin/omega-blackbox-linux-arm64
BUILT="$BUILT bin/omega-blackbox-linux-arm64"

cat om/omega_blackbox_zk.om | "$OMC" > bin/omega-blackbox-zk-linux-arm64.tmp
chmod +x bin/omega-blackbox-zk-linux-arm64.tmp
mv -f bin/omega-blackbox-zk-linux-arm64.tmp bin/omega-blackbox-zk-linux-arm64
BUILT="$BUILT bin/omega-blackbox-zk-linux-arm64"

cat om/omega_blackbox_gb10.om | "$OMC" > bin/omega-blackbox-gb10-linux-arm64.tmp
chmod +x bin/omega-blackbox-gb10-linux-arm64.tmp
mv -f bin/omega-blackbox-gb10-linux-arm64.tmp bin/omega-blackbox-gb10-linux-arm64
BUILT="$BUILT bin/omega-blackbox-gb10-linux-arm64"

# 2. Static Linux x86_64 ELF (Cloud VMs / WSL 2)
{ printf 'target x86linux\nom2\n'; cat $UNITS; } | "$OMC" > bin/omega-blackbox-linux-x86_64.tmp
chmod +x bin/omega-blackbox-linux-x86_64.tmp
mv -f bin/omega-blackbox-linux-x86_64.tmp bin/omega-blackbox-linux-x86_64
BUILT="$BUILT bin/omega-blackbox-linux-x86_64"

{ printf 'target x86linux\n'; cat om/omega_blackbox_zk.om; } | "$OMC" > bin/omega-blackbox-zk-linux-x86_64.tmp
chmod +x bin/omega-blackbox-zk-linux-x86_64.tmp
mv -f bin/omega-blackbox-zk-linux-x86_64.tmp bin/omega-blackbox-zk-linux-x86_64
BUILT="$BUILT bin/omega-blackbox-zk-linux-x86_64"

# 3. Native Apple Silicon macOS Mach-O (built when omc supports target a64macos)
if printf 'target a64macos\nom2\nfn main to int\nret 0\nend\n' | "$OMC" >/dev/null 2>&1; then
  { printf 'target a64macos\nom2\n'; cat $UNITS; } | "$OMC" > bin/omega-blackbox-macos.tmp
  chmod +x bin/omega-blackbox-macos.tmp
  codesign --force --sign - bin/omega-blackbox-macos.tmp 2>/dev/null || true
  mv -f bin/omega-blackbox-macos.tmp bin/omega-blackbox-macos
  BUILT="$BUILT bin/omega-blackbox-macos"

  { printf 'target a64macos\n'; cat om/omega_blackbox_zk.om; } | "$OMC" > bin/omega-blackbox-zk-macos.tmp
  chmod +x bin/omega-blackbox-zk-macos.tmp
  codesign --force --sign - bin/omega-blackbox-zk-macos.tmp 2>/dev/null || true
  mv -f bin/omega-blackbox-zk-macos.tmp bin/omega-blackbox-zk-macos
  BUILT="$BUILT bin/omega-blackbox-zk-macos"
elif [ "$HOST_OS" = "Darwin" ]; then
  echo "error: host is macOS but $OMC does not support target a64macos" >&2
  exit 2
else
  echo "note: skipping a64macos targets ($OMC on $HOST_OS targets Linux ELF)"
fi

echo "Built pure seeded OM-2 binaries (zero C, zero libc, zero OpenSSL, zero npm/pip):"
for b in $BUILT; do
  sz=$(wc -c < "$b" | tr -d ' ')
  sha=$(shasum -a 256 "$b" | awk '{print $1}')
  kind=$(file -b "$b")
  printf "  %-36s %7s bytes  sha256=%s  (%s)\n" "$b" "$sz" "$sha" "$kind"
done
