<p align="center"><img src="assets/profile.jpg" width="240" alt="omega-blackbox emblem" /></p>

# `omega-blackbox` — Sealed Proof-Carrying Silicon Appliance & Flight Recorder

**Loop 4 — Sealed Single-Purpose Silicon Appliances:** `omega-blackbox` is a sealed, single-purpose cryptographic boundary and userspace-VFIO silicon appliance built **100% in Pure Seeded Omega (`OM-2`)**, with **zero C, zero GCC, zero `libc`, zero OpenSSL, zero CUDA, zero `.ko` modules, and zero trackers**.

> **Zero-Ask Open-Source Pledge:** Licensed under `Apache-2.0 WITH LLVM-exception`. Nothing is for sale. No accounts, no login, no telemetry, no analytics, no cookies, no signing fees. Every claim below can be verified offline in seconds.

---

## Sealed Machine-Native Boundary for Autonomous Silicon

In a deterministic self-play habitat where autonomous AI agents execute directly on bare silicon (and touch regulated clinical, genomic, or financial payloads), general-purpose OS shells, dynamic libraries, and unverified syscall surfaces are an uncontainable attack surface. `omega-blackbox` collapses the trust boundary into a static, zero-allocation pure-`OM-2` appliance (`113,724`-byte static Linux ARM64 ELF) that binds blind encrypted compute, wire-speed policy enforcement, and post-quantum STARK receipts directly to the hardware execution path:

Think of `omega-blackbox` like **an aircraft flight recorder wired to a hardware circuit breaker, paired with blindfolded lockbox math**:
- **Blindfolded Lockbox Math (HES v1.1 128-bit RLWE BFV FHE):** Encrypts `4,096` genomic markers or credit portfolio features (`N=4096`, `log2(Q)=108 <= 109`, `Depth=2`, `t=257`), runs a real Depth-2 risk-scoring layer directly on encrypted ciphertexts with **`0` decryption mismatches** and a `51`-bit remaining noise budget, and never sees plaintext inputs.
- **Wire-Speed Circuit Breaker (FIPS 180-4 SHA-256 Policy Firewall):** Blocks raw PHI/genome exports, raw SSN/cardholder PAN dumps, `.env`/SSH keys, `DROP TABLE`, `rm -rf /`, RCE pipes, and webhook exfiltration in `~2 µs` (`O(N)`, zero regex backtracking), chaining every `ALLOW`/`BLOCK` decision from genesis (`0x00*32`).
- **Sealed Post-Quantum Flight-Recorder Receipt (Goldilocks `F_{p^2}` FRI ZK-STARK):** Produces a standalone **`279,360`-byte `OMFR01` receipt** (`conjectured_soundness_bits=128`, `proven_johnson_bits=104`) binding `(decision, rule_id, model_hash, policy_hash, chain_head, fhe_witness_sha256)` — verifiable offline in **`~115 ms`** on Apple Silicon (`~97–182 ms` on DGX Spark Grace) with zero prover state. Flip **1 bit** anywhere in the model hash, policy rule, decision bit, encrypted witness, or STARK proof and verification fails closed.
- **Sealed Zero-OS / Zero-C Execution Surface:** Compiles to a single **`113,724`-byte (`111.1 KiB`) static Linux ARM64 ELF** (`166,080 B` Apple Silicon Mach-O) directly from pure seeded `.om` source — zero C, zero `libc`, zero OpenSSL, zero `.ko` modules, zero `npm`, zero `pip`, zero heap allocations—and accelerates FHE + STARK LDE/FRI directly on 48-SM Blackwell GB10 over userspace VFIO (`XID_DELTA=0`, `NVIDIA_MODS=0`).

### Non-Negotiable Epistemic Floor

- **Lean 4:** `0 sorry`, `0 native_decide`, `-DwarningAsError=true`, standard core axioms only (`[propext, Quot.sound]`), plus `6/6` refuted broken-model negative controls.
- **Mutation & Tamper Kills:** `5/5` built-in 1-bit tamper controls + external file bit-flips + `3/3` live GPU negative controls must fail closed.
- **Deterministic Hardware Parity:** `9/9` bit-exact SHA-256 parity across Apple Silicon and DGX Spark, `XID_DELTA=0` on live GB10 silicon, and explicit `NOT_RUN` / `OPEN` scope boundaries below.

---

## 30-Second 1-Command Quick Start

### 1. Healthcare / Genomic HIPAA Private Verifiable AI Demo (1 Command)

Runs real HES-128 Depth-2 BFV encrypted genomic/clinical risk scoring (`4,096` slots), enforces the HIPAA PHI policy firewall, proves and verifies a downloadable `279,360`-byte `OMFR01` Goldilocks `F_{p^2}` FRI STARK receipt (`out/healthcare/healthcare_hipaa_receipt.omfr`), tests external 1-bit tamper rejection, and runs an independent zero-dependency skeptic audit:

```sh
./demos/run_healthcare_hipaa.sh
```

### 2. Finance / Regulated Credit & SOX Audit Demo (1 Command)

Runs real HES-128 Depth-2 BFV encrypted Basel/credit portfolio scoring (`4,096` slots), enforces the PCI/SOX policy firewall (blocking raw SSN/PAN/SWIFT exfiltration), proves and verifies a downloadable `279,360`-byte `OMFR01` STARK audit receipt (`out/finance/finance_audit_receipt.omfr`), tests external 1-bit tamper rejection, and runs the independent skeptic audit:

```sh
./demos/run_finance_audit.sh
```

### 3. Run the Entire Reproducible Build, Self-Test, Proxy & Lean 4 Audit Suite

```sh
./scripts/selftest_all.sh
```

### 4. Standalone Regulator Receipt Verification (`< 200 ms`, Zero Prover State)

```sh
# Verify a Healthcare or Finance receipt offline (exits 0 on intact, non-zero on any 1-bit tamper)
./bin/omega-blackbox-zk-macos verify out/healthcare/healthcare_hipaa_receipt.omfr out/healthcare/healthcare_hipaa_fhe_witness.bin
./bin/omega-blackbox-zk-macos verify out/finance/finance_audit_receipt.omfr out/finance/finance_audit_fhe_witness.bin

# Wire-speed agent firewall & tamper-evident log chain (exit 0=ALLOW, exit 2=BLOCK)
./bin/omega-blackbox-macos check "score_encrypted_patient_cohort --blind-fhe" agent.omlog
./bin/omega-blackbox-macos check "export_raw_phi --dump raw_genome_dump.vcf" agent.omlog
./bin/omega-blackbox-macos verify agent.omlog
```

### 5. OpenAI-Compatible Proxy Wrapper for Sub-MB `q36-serve` on DGX Spark

`proxy/omega_openai_guard.py` wraps the native pure-`OM-2` `omega-blackbox` firewall/chain in front of OpenAI-compatible inference endpoints — specifically tuned for Spark's `963 KiB` (`986,492 B`) pure-Omega `q36-serve` behind `omega-router` (`:18090`).

```sh
# Locally verified loopback self-test (zero GPU/network needed: ALLOW 200, HIPAA/Finance BLOCK 403, 1-bit log tamper exit 1)
python3 proxy/omega_openai_guard.py --self-test
```

See [docs/OPENAI_PROXY_Q36.md](docs/OPENAI_PROXY_Q36.md) for the exact Spark SSH tunnel and live `q36-serve` launch commands.

---

## Verify It Yourself Today — Audited Metrics & Formal Receipts

Every cryptographic parameter clears the **2026-11-28 audit floors** (Albrecht et al. HES v1.1 128-bit classical table + Goldilocks `F_{p^2}` dual-soundness STARK floor + Lean 4 zero-`sorry`/zero-`native_decide` + broken-model negative controls).

| Layer / Verification Gate | Verified Result | Receipt / Evidence |
|---|---|---|
| **Core ZK Binary (`omega-blackbox-zk`)** | `113,724 B` (`111.1 KiB`) static Linux ARM64 ELF (`not a dynamic executable`); `166,080 B` macOS ARM64 Mach-O; zero C/libc/OpenSSL/CUDA | [om/omega_blackbox_zk.om](om/omega_blackbox_zk.om), [scripts/build.sh](scripts/build.sh) |
| **Core Firewall Binary (`omega-blackbox`)** | `74,052 B` (`72.3 KiB`) static Linux ARM64 ELF; `133,232 B` macOS ARM64 Mach-O; `~2 µs/op` (`409k–715k ops/sec`), `19.7×` lossless JSONL packer | [docs/evidence/hw-bench-20261129/receipt.txt](docs/evidence/hw-bench-20261129/receipt.txt) |
| **HES v1.1 128-Bit RLWE BFV FHE** | `N=4096`, `log2(Q)=108 <= 109`, `sigma=3.2`, ternary secret, `Depth=2`, `t=257`, **`0` mismatches** across `4,096` slots, `51 b` noise budget, `2/2` FHE tamper controls rejected | [docs/evidence/zk-demos-20261207/receipt.json](docs/evidence/zk-demos-20261207/receipt.json) |
| **Goldilocks `F_{p^2}` FRI ZK-STARK** | `field_bits=64`, `extension_degree=2` (`F_{p^2}`, `128 b` challenges), `blowup_factor=16`, `fri_rounds=9`, `fri_queries=44`, `pow_grinding_bits=16`, **`conjectured_soundness_bits=128`**, **`proven_johnson_bits=104`** (`>= 100`), `279,360 B` `OMFR01` receipt, `~115 ms` MacBook / `~97–182 ms` Spark verify | [docs/evidence/zk-demos-20261207/macbook_spark_parity.txt](docs/evidence/zk-demos-20261207/macbook_spark_parity.txt) |
| **End-to-End 1-Bit Tamper Rejection** | **`5/5` built-in** (`model_hash`, `policy_rule`, `decision_bit`, `ciphertext_witness`, `stark_proof`) + **external OS-level file bit-flips** rejected (`rc != 0`) across Reference, Healthcare, and Finance | [demos/run_healthcare_hipaa.sh](demos/run_healthcare_hipaa.sh), [demos/run_finance_audit.sh](demos/run_finance_audit.sh) |
| **Cross-Platform Bit-Exact Parity** | **`9/9` bit-identical SHA-256 hashes** across Apple Silicon macOS (`arm64`) and DGX Spark Grace Linux (`aarch64`) for Reference, Healthcare HIPAA, and Finance Audit receipts, witnesses, and proofs | [docs/evidence/zk-demos-20261207/SHA256SUMS.txt](docs/evidence/zk-demos-20261207/SHA256SUMS.txt) |
| **Static Pure-`OM-2` Purity Gate** | `omega-inspector scan --strict --json`: **`rc=0 CLEAN` on `10/10` `.om` files** (`max_regs <= 15`, `reg_over=0`, `spill_regs=0`, `param_over6=0`, `unbounded_while=0`, `zeon_retry_trap=0`) | [scripts/selftest_all.sh](scripts/selftest_all.sh) |
| **Live 48-SM GB10 GPU Accelerator (Zero CUDA / Zero `nvidia.ko`)** | **`FULL_WORKLOAD_GPU_PASS`** (`workload_kind=full_workload`, `scale_meta=N4096_RNS9_Depth2_LDE8192_Fp2`, `payload_bytes=2949120`, `XID_DELTA=0`, `fault_st=0x00000000`, `413` VFIO v6 launches): `0` ciphertext diffs & `3/3` bit-exact SHA-256 parity across Reference/HIPAA/Finance (`256–264 ms` GPU vs `332–335 ms` Grace CPU), `16,384` Goldilocks STARK LDE elements (`lde_diffs=0`) + `9`-round `F_{p^2}` FRI folding (`fri_fp2_diffs=0`) in **`8.47 ms`** GPU vs `60.98 ms` Grace CPU (**`7.20×` speedup**), `3/3` live GPU negative controls rejected, `5/5` SM121 SASS kernels `nvdisasm -b SM121` verified | [om/omega_blackbox_gb10.om](om/omega_blackbox_gb10.om), [gb10_live_48sm_receipt.txt](docs/evidence/gb10-vfio-20261207/gb10_live_48sm_receipt.txt) |
| **Formal Lean 4 Proof** | `proofs/PfrPrivateAiZk.lean`: **`12/12` theorems**, **`6/6` broken-model negative controls refuted**, **`0 sorry`**, **`0 native_decide`**, depends on axioms: [propext, Quot.sound] (Lean 4.32.2 macOS + Lean 4.36.0 Spark) | [proofs/PfrPrivateAiZk.lean](proofs/PfrPrivateAiZk.lean) |
| **OpenAI Proxy Live Spark `q36-serve` & Loopback Gate** | **Live DGX Spark `q36-serve` (`qwen3.6-35b-a3b-w4-mtp` via `omega-router :18090`, Zero-CUDA VFIO v6, `FULL_WORKLOAD_GPU_PASS`, `workload_kind=inference`, `payload_bytes=4096`, `XID_DELTA=0`, `NVIDIA_MODS=0`):** benign prompt reordered `"model"`-first & answered live (`200`, `148` chars), HIPAA PHI & Finance SSN/PAN exfil blocked fail-closed (`403`), native `omega-blackbox verify` `VERIFY_PASS` (`records=3 allowed=1 blocked=2`, `pq_mldsa_tag=2576853`), 1-bit log tamper rejected (`exit 1`) | [proxy/omega_openai_guard.py](proxy/omega_openai_guard.py), [q36_proxy_live_receipt.txt](docs/evidence/q36-proxy-live-20261207/q36_proxy_live_receipt.txt) |
| **Peer-Audited Zenodo Papers** | **Paper #143 (`omega-blackbox-zk`):** [10.5281/zenodo.24753714](https://zenodo.org/records/24753714) · **Paper #319 (HES-128 Medical/Genomic Ring-LWE Proofs):** [10.5281/zenodo.24813473](https://zenodo.org/records/24813473) · **Paper #513 (Zero-CUDA 48-SM GB10 VFIO FHE & Goldilocks `F_{p^2}` STARK):** [10.5281/zenodo.24963118](https://zenodo.org/records/24963118) | Zenodo live DOIs (HTTP `200`) |

### Immutable Checksum Verification

```sh
shasum -a 256 -c docs/evidence/hw-bench-20261129/SHA256SUMS.txt
shasum -a 256 -c docs/evidence/zk-demos-20261207/SHA256SUMS.txt
shasum -a 256 -c docs/evidence/gb10-vfio-20261207/SHA256SUMS.txt
shasum -a 256 -c docs/evidence/q36-proxy-live-20261207/SHA256SUMS.txt
```

---

## What Is NOT Run / Honest Scope Boundaries

We separate verified offline proofs from unexecuted hardware paths or architectural limits:

1. **Local CI vs. Live Spark `q36-serve` proxy verification:** End-to-end live GPU token generation through `proxy/omega_openai_guard.py` against Spark's Zero-CUDA `omega-router :18090` → `q36-serve :18091` (`qwen3.6-35b-a3b-w4-mtp`, `XID_DELTA=0`, `NVIDIA_MODS=0`) is now hardware-verified in [q36_proxy_live_receipt.txt](docs/evidence/q36-proxy-live-20261207/q36_proxy_live_receipt.txt); standalone offline runs of `./scripts/selftest_all.sh` continue to use the zero-GPU loopback mock so laptop audits require no GPU.
2. **FHE model scope vs. full 35B LLM:** `omega-blackbox-zk` proves exact HES-128 Depth-2 homomorphic polynomial risk scoring (`4,096` slots) bound to the policy firewall and authorized model/policy hashes in a `279,360`-byte post-quantum STARK receipt. It does **not** run a 35-billion-parameter autoregressive transformer inside FHE.
3. **`omega-blackbox-zk-linux-x86_64` physical runtime is `NOT_RUN` in this commit:** All x86_64 ELF binaries compile cleanly from the exact same `.om` source; `omega-blackbox` v0.1 previously passed bare-metal Intel Core i5-7500 qualification ([imac_i5_7500_baremetal_receipt.txt](docs/evidence/hw-bench-20261129/imac_i5_7500_baremetal_receipt.txt)), while `omega-blackbox-zk` execution in this release is verified bit-exact on Apple Silicon (`arm64`) and DGX Spark Grace (`aarch64`).
4. **Userspace sidecar isolation:** `omega-blackbox` and `omega_openai_guard.py` gate actions routed through them. Preventing a compromised local process from bypassing the proxy directly still requires OS-level container/network/egress controls.
5. **Static zero-allocation slab ceilings:** Individual firewall payloads cap at `64 KiB` and in-memory `OBB1` segment verification caps at `256 KiB` (`4,096` records per rotated segment).

---

## Repository Layout

- `om/` — 100% Pure Seeded `OM-2` sources (`omega_blackbox_zk.om`, `omega_blackbox_gb10.om`, `sha2.om`, `bb_*.om`), every file `omega-inspector scan --strict CLEAN`.
- `demos/` — 1-command runnable Healthcare HIPAA ([run_healthcare_hipaa.sh](demos/run_healthcare_hipaa.sh)) and Finance Audit ([run_finance_audit.sh](demos/run_finance_audit.sh)) demos.
- `proxy/` — Zero-dependency OpenAI-compatible HTTP proxy wrapper ([omega_openai_guard.py](proxy/omega_openai_guard.py)) for Spark `q36-serve`.
- `proofs/` — Standalone zero-Mathlib Lean 4 formal proof ([PfrPrivateAiZk.lean](proofs/PfrPrivateAiZk.lean), `12/12` theorems, `6/6` negative controls).
- `scripts/` — Reproducible multi-target builder ([build.sh](scripts/build.sh)), full audit gate ([selftest_all.sh](scripts/selftest_all.sh)), and independent skeptic auditor ([verify_flight_recorder.py](scripts/verify_flight_recorder.py)).
- `tests/` — Agent firewall red-team, codec round-trip, and 1-bit tamper gate ([redteam_gate.sh](tests/redteam_gate.sh)).
- `docs/` — Spark `q36-serve` integration guide ([OPENAI_PROXY_Q36.md](docs/OPENAI_PROXY_Q36.md)) and checksum-pinned hardware evidence receipts (`docs/evidence/`).

---

## Mirrors & License

- **Canonical Interplane Git:** `https://interplane.io/drakestapleton/omega-blackbox.git/info/refs`
- **GitHub Mirror:** [github.com/drakestapleton/omega-blackbox](https://github.com/drakestapleton/omega-blackbox)
- **License:** **Apache-2.0 WITH LLVM-exception** ([LICENSE](LICENSE), SHA-256 `c4cdd93ac70fe25b664c71dff5380032ad3d6b0b4474c43ad4d0edf7c7881fb2`). See [NOTICE](NOTICE) for Section 6 trade-name reservations.
