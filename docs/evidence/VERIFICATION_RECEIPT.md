# `omtls` Hardware & Formal Verification Receipt

- **Date:** `2026-12-07`
- **Primary Test Host:** DGX Spark Grace AArch64 (`Linux aarch64`, `FEAT_DIT` hardware enabled, pinned `omc` per `PIN`)
- **Secondary Lean / Static Audit Host:** Apple Silicon MacBook (`Darwin arm64`)
- **Pure-Omega Purity:** `100%` pure seeded `OM-2` (`zero` C, `zero` `gcc`, `zero` `libc`, `zero` OpenSSL linked, `zero` dynamic libraries).

## 1. Static Linux AArch64 ELF Build (`build/omtls`)

- `build/omtls`: **`606,596` bytes** (`592.4 KiB`)
- `file build/omtls`: `ELF 64-bit LSB executable, ARM aarch64, version 1 (SYSV), statically linked, no section header`
- `ldd build/omtls`: `not a dynamic executable`
- `SHA-256 (build/omtls)`: `f715a274b2a47980da993ed4de44bec4f16ab23bf33a68291cbce387213a6539`
- `build/boot`: `18,712` bytes; `build/gate`: `46,284` bytes.

## 2. Gate & Interop Results (DGX Spark Linux AArch64)

| Suite | Command | Outcome | Elapsed |
|---|---|---|---:|
| **Quickstart Gate** | `sh scripts/quickstart.sh` (`tests/GATE.fast`) | **`OMTLS GATE PASS steps=11 failed=0 mutants-killed=4/4`** | `38 s` |
| **Full Cryptographic & X.509 Gate** | `sh scripts/quickstart.sh --full` (`tests/GATE`) | **`OMTLS GATE PASS steps=88 failed=0 mutants-killed=57/57`** | `309 s` |
| **Constant-Time Machine-Code Scan** | `ctscan ctcore` + `ctmut ct_eq16_rolled_branch` | **`words=87660 condbr=0 div=0 regmem=0 indirect=0`**; mutant killed (`condbr=4 regmem=2 indirect=1`) | included |
| **OpenSSL `s_server` Oracle** | `build/drv_interop tests/fixtures/srv /usr/bin/openssl` | **`PASS interop cases=6`** (RSA/ECDSA × AES-128-GCM/ChaCha20-Poly1305, TLS 1.2 refused `alert=70`, P-256-only refused `alert=40`) | `< 2 s` |
| **Live Internet TLS 1.3 Handshake** | `HEAD /` -> `build/omtls interplane.io 443` | **`HTTP/1.1 200 OK`** (`suite=0x1303`, `scheme=0x0403`, `Server: omega-edge-v3`) | `< 1 s` |

## 3. Static `.om` Audit (`omega-inspector`)

- `sh omega-harness/scripts/check-omega-inspector.sh --repo .`: `scanned=53 clean=47 advisory=6 blocked=0` (`zeon_retry_trap=0`, `unbounded_while=0`, `nested_new=0`, `long_ident=0`, `call_cycles=0`).
- Modified test driver `tests/drv/x509.om` (`omega-inspector scan --strict --json`): `rc=0`, `verdict=CLEAN`, `functions=18`, `max_regs=12`.
- The 6 advisory files (`src/b64.om`, `src/ct/aes.om`, `src/hkdf.om`, `src/tls.om`, `tests/srv/tlssrv.om`, `vendor/omega-mcp/sha256-om2.om`) use `omtls` multi-file `export fn` / OM-2 `abstract` (`shactx`) / `fresh` syntax validated directly by the pinned `omc` compiler and `ctscan` + 57/57 mutation gate.

## 4. Lean 4 Formal Models (`proofs/Omtls.lean`)

Verified with `lean -DwarningAsError=true proofs/Omtls.lean` on both Apple Silicon macOS (`Lean 4.32.2`, `rc=0`) and DGX Spark Linux AArch64 (`Lean 4.36.0`, `rc=0`):

- **Broken-model negative controls (`negative_controls: PASS`, `4/4` `broken_model_controls` refuted):** `neg_ctrl_oversized_protected_record_overflows_buf`, `neg_ctrl_nonce_without_seq_collides`, `neg_ctrl_seq_wrap_hits_zero`, `neg_ctrl_duplicate_hkdf_label_breaks_distinct`.
- **`#print axioms` hygiene:** `0 sorry`, `0 native_decide`, axioms strictly subset of `[propext, Classical.choice, Quot.sound]` (`4/15` axiom-free `[]`).

```yaml
audit_metadata:
  schema_version: "2026-11-28"
  lean_proof:
    file: "proofs/Omtls.lean"
    lean_version: "4.36.0"
    theorems_total: 15
    theorems_proved: 15
    sorry_count: 0
    native_decide_count: 0
    axioms: [propext, Classical.choice, Quot.sound]
    broken_model_controls:
      - { name: "neg_ctrl_oversized_protected_record_overflows_buf", refuted: true }
      - { name: "neg_ctrl_nonce_without_seq_collides", refuted: true }
      - { name: "neg_ctrl_seq_wrap_hits_zero", refuted: true }
      - { name: "neg_ctrl_duplicate_hkdf_label_breaks_distinct", refuted: true }
```
