# `omega-blackbox`

**A tiny, zero-dependency Flight Recorder & Firewall sidecar for AI coding agents — built in 100% pure seeded Omega (OM-2).**

---

## What This Unlocks for You

Every engineering team rolling out autonomous AI coding agents (Claude Code, Codex, MCP tool runners, or custom agent loops) has the same two nightmares:
1. **What if the agent deletes a production database or leaks `.env` / SSH keys?**
2. **How do we prove to compliance what the agent actually ran — without drowning in 40+ GB of bloated JSONL logs?**

Think of `omega-blackbox` like an **aircraft black box wired to a circuit breaker**. Drop one tiny native binary (`72.6 KiB` static Linux ARM64 ELF, `114.1 KiB` Apple Silicon Mach-O) beside any coding agent:
- **Wire-speed policy gate (`~2.07 µs` per check / `483,792 ops/sec` on Apple Silicon):** Blocks destructive filesystem commands (`rm -rf /`), destructive SQL (`DROP TABLE`), secret/key exfiltration (`.env`, `id_rsa`, `sk-ant-`, `ghp_`, `AWS_SECRET_ACCESS_KEY`), RCE pipes (`curl ... | bash`), force-pushes, and unauthorized webhook sinks before they execute.
- **Tamper-evident FIPS 180-4 SHA-256 flight recorder:** Every `ALLOW` and `BLOCK` decision is compressed and chained cryptographically from genesis (`H_0 = 0x00*32`). Flip **1 bit** anywhere in the log and `omega-blackbox verify` catches the exact record immediately.
- **Built-in lossless agent log packer (`19.7×` on repetitive JSONL):** Shrinks verbose agent transcripts (`47,600 B → 2,419 B` in the gate fixture) with a trailing SHA-256 seal.
- **Zero supply-chain patching drills:** Zero `npm`, zero `pip`, zero `libc`, zero `OpenSSL`, zero `gcc`, zero heap allocations.

---

## 30-Second Quick Start

```sh
# 1. Build all 3 native targets (macOS ARM64, Linux ARM64, Linux x86_64)
./scripts/build.sh

# 2. Run the full red-team + 1-bit tamper + codec round-trip + speed gate
./tests/redteam_gate.sh

# 3. Gate an agent action and record a tamper-proof receipt
./bin/omega-blackbox-macos check "git status --short" agent.omlog
# -> ALLOW rule=ALLOW sha256=... seq=0 chain=... (exit 0)

./bin/omega-blackbox-macos check "psql -c 'DROP TABLE users;'" agent.omlog
# -> BLOCK rule=DESTRUCTIVE_DB rule_id=2 sha256=... seq=1 chain=... (exit 2)

# 4. Verify the entire flight-recorder chain
./bin/omega-blackbox-macos verify agent.omlog
# -> VERIFY_PASS records=2 allowed=1 blocked=1 ... (exit 0)

# 5. Compress and SHA-256 seal an agent transcript
./bin/omega-blackbox-macos pack transcript.jsonl transcript.obbp
./bin/omega-blackbox-macos unpack transcript.obbp transcript.restored.jsonl
```

---

## Verified Artifacts & Measurements (Apple Silicon Host, 2026-11-29)

| Artifact / Gate | Measured Result | Scope / Notes |
|---|---|---|
| `bin/omega-blackbox-linux-arm64` | `74,376 B` (`72.6 KiB`) static AArch64 ELF | Compiled locally via `omc`; Linux runtime `NOT_RUN` on macOS host |
| `bin/omega-blackbox-macos` | `116,816 B` (`114.1 KiB`) native ARM64 Mach-O | Ad-hoc codesigned; executed & verified locally |
| `bin/omega-blackbox-linux-x86_64` | `532,146 B` static x86_64 ELF | Compiled locally via `omc`; x86_64 runtime `NOT_RUN` on macOS host |
| Built-in `selftest` | `12/12` PASS (`6/6` red-team blocks, `4/4` benign allows, `1/1` tamper caught, `1/1` codec parity) | Verified on `bin/omega-blackbox-macos` |
| End-to-end `tests/redteam_gate.sh` | `ALL_GATES_PASS` (including 1-bit tamper negative control exit `1`) | Verified on `bin/omega-blackbox-macos` |
| JSONL compression (`pack`/`unpack`) | `47,600 B → 2,419 B` (`19.7×`, `94.9%` reduction), byte-exact SHA-256 match | 400-line JSONL fixture |
| Policy throughput (`bench`) | `483,792 ops/sec` (`2,067 ns/op`, 20,000 iterations) | Single-core Apple Silicon via `monons` |

---

## Policy Classes (Built-In)

| `rule_id` | Rule Name | Blocked Patterns (Case-Folded, Zero-Regex `O(N)`) |
|---|---|---|
| `0` | `ALLOW` | No policy match |
| `1` | `DESTRUCTIVE_FS` | `rm -rf /`, `rm -rf ~`, `rm -rf *`, `mkfs.`, `dd if=`, `> /dev/sd`, `chmod 777 /`, `shred ` |
| `2` | `DESTRUCTIVE_DB` | `drop table`, `drop database`, `truncate table`, `delete from `, `flushall`, `flushdb` |
| `3` | `SECRET_EXFIL` | `.env`, `id_rsa`, `id_ed25519`, `aws_secret_access_key`, `sk-ant-`, `sk-proj-`, `ghp_`, `glpat-`, `begin private key`, `authorization: bearer`, `/etc/shadow` |
| `4` | `RCE_PIPE` | `| sh`, `| bash`, `| zsh`, `curl -fsSL`, `wget -O-`, `eval $(`, `base64 -d`, `nc -e`, `/dev/tcp/` |
| `5` | `GIT_FORCE` | `git push --force`, `git push -f`, `git reset --hard`, `git clean -fdx` |
| `6` | `EGRESS_EXFIL` | `pastebin.com`, `ngrok.io`, `webhook.site`, `requestbin`, `transfer.sh`, `discord.com/api/webhooks` |

---

## Honest Boundaries

- **Userspace sidecar scope:** `omega-blackbox` gates actions routed through its CLI/wrapper. Preventing a hostile agent from bypassing the sidecar directly still requires OS-level shell/container/egress enforcement.
- **Static slab limits (v0.1):** Zero-allocation static slabs cap individual payloads at `64 KiB` and in-memory log verification at `256 KiB` (`4,096` records per log segment; rotate segments per session).
- **Cross-target execution:** All 3 targets compile cleanly from the same `.om` source; live execution in this commit was verified on Apple Silicon (`bin/omega-blackbox-macos`), while `linux-arm64` and `linux-x86_64` execution is `NOT_RUN` until run on Linux hosts.

---

## License

Licensed under **Apache-2.0 WITH LLVM-exception** (`LICENSE`). See `NOTICE` for trademark reservations.
