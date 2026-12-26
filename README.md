<p align="center"><img src="assets/profile.jpg" width="240" alt="omtls emblem" /></p>

# `omtls`

**A complete RFC 8446 TLS 1.3 client, X.509 certificate validator, and constant-time cryptographic suite compiled from pure seeded Omega (`OM-2`) to a single static Linux AArch64 executable — zero C, zero `gcc`, zero `libc`, zero OpenSSL, zero dynamic libraries.**

Nothing here is for sale. There is no login, no email wall, no waitlist, no telemetry, and no cookies. Every `.om` source file, NIST CAVP / Wycheproof / RFC 8448 vector, 27-case hostile TLS server, 57-mutant security gate, and Lean 4 model proof is in this repository so you can rebuild and check every single claim offline.

> **Looking for the TLS 1.3 server & Layer-4 SNI reverse proxy?**
> `omtls` is the pure-Omega RFC 8446 **client** and constant-time cryptographic library (used by [`mailhand`](https://interplane.io/drakestapleton/mailhand) for IMAP/SMTP without OpenSSL). Its sibling production **server and L4 SNI reverse proxy** — [`omega-edge`](https://interplane.io/drakestapleton/omega-edge) ([GitHub](https://github.com/drakestapleton/omega-edge)) — shares the same zero-C pure-`OM-2` philosophy and is published in Paper [`10.5281/zenodo.24730300`](https://zenodo.org/records/24730300) (`581 KiB` total static ELFs on Raspberry Pi 5: `omega-sni`, `omega-edge-v3-opt`, and `omega-tunnel`; `3,312.6 RPS`, `290.5 ms` p99, `12.96 MiB` RAM over a 120-second `397,513`-request soak vs `nginx/1.28.3` at `2,442.0 RPS`, `665.5 ms` p99, `58.77 MiB` RAM).

---

## What This Unlocks For You

Conventional TLS stacks ask you to trust millions of lines of C (`OpenSSL`, `glibc`, `libcrypto`, dynamic loaders) where one out-of-bounds read, forgotten bounds check, or silent branch on secret key material turns an encrypted socket into Heartbleed or a timing oracle.

Think of `omtls` like a **sealed mechanical vault lock machined from one solid block of steel** instead of bolted together from third-party parts:

- **Zero C, zero OpenSSL, zero heap allocation:** Compiled straight from pure seeded Omega (`OM-2`) into one ~593 KiB static Linux AArch64 binary (`ldd: not a dynamic executable`) that speaks directly to the Linux kernel via checked Omega host words and never spawns subprocesses.
- **Constant-time verified on emitted machine code (`ctscan`):** Every secret-handling primitive lives in `src/ct/` using fixed-size stack arrays, unrolled loops, and constant indices. The gate disassembles and scans every AArch64 instruction emitted by the compiler (`87,660` words) and refuses **any** conditional branch (`B.cond`, `CBZ`, `CBNZ`, `TBZ`, `TBNZ`), **any** integer divide (`UDIV`/`SDIV`), **any** register-offset load/store, and **any** indirect branch (`BR`/`BLR`) — plus kills a deliberate constant-time mutant (`ct_eq16_rolled_branch`) to prove the scanner cannot sleep.
- **Hostile-server & mutation-tested security:** A pure-Omega hostile TLS server (`tests/srv/tlssrv.om`) fires 27 adversarial scenarios (bad `Finished`, bad `CertificateVerify`, wrong SAN, expired cert, untrusted root, TLS 1.2 downgrade sentinel, low-order X25519 share, unsolicited extension, plaintext after key change, bad AEAD MAC, truncation without `close_notify`), and the full gate kills **57/57** deliberate security-check mutants.
- **No external cryptographic audit yet:** Read [What It Is Not (Honest Boundaries)](#what-it-is-not-honest-boundaries) before relying on `omtls` in production.

---

## 30-Second Quickstart (Linux AArch64)

You need only this repository and the pinned `seed/out/omc` compiler named in [`PIN`](PIN) (the single source of truth; `build/gate` refuses any other compiler).

```sh
# 1. Place the pinned omc binary from omega-mv at ./omc (exact commit/sha256 in PIN)
PIN_REV=$(awk '/^omega-mv /{print $2}' PIN)
git --git-dir /path/to/omega-mv.git cat-file blob "${PIN_REV}:seed/out/omc" > omc && chmod 755 omc

# 2. Run the quickstart gate (~38s: builds omtls, runs ctscan, RFC 8448 replay, 27-case hostile server, TLS mutants)
sh scripts/quickstart.sh

# 3. Or run the full 88-step / 57-mutant cryptographic & X.509 verification gate
sh scripts/quickstart.sh --full
```

Run a real TLS 1.3 connection directly from the CLI:

```sh
# Usage: build/omtls HOST PORT [ROOTS [ALPN [CONNECT-ADDRESS]]]
printf 'HEAD / HTTP/1.1\r\nHost: interplane.io\r\nConnection: close\r\n\r\n' \
  | build/omtls interplane.io 443
```

`build/boot UNIT` joins the source files in `units/UNIT.list` and compiles them. Other Omega programs can embed `omtls` directly as a library using `units/lib.list`.

---

## What It Implements

- **TLS 1.3 (RFC 8446), client side only:** Refuses TLS 1.2 and older with a defined error; never downgrades.
- **Cipher suites & key exchange:** `TLS_CHACHA20_POLY1305_SHA256` (`0x1303`), `TLS_AES_128_GCM_SHA256` (`0x1301`), and `X25519`.
- **Full X.509 path building & validation:** Checks server certificate chains against a PEM trust store (e.g. `/etc/ssl/certs/ca-certificates.crt`) — validity dates, `subjectAltName` host/IP matching, `basicConstraints` and `pathLenConstraint`, `keyUsage`, `extKeyUsage`, `nameConstraints` (DNS), unknown critical extension refusal, RSA PKCS#1 v1.5 / RSA-PSS certificate signatures, and RSA-PSS / ECDSA P-256 / P-384 `CertificateVerify`.
- **Protocol hygiene:** SNI, optional ALPN, `Finished` verification, alerts, `KeyUpdate` in both directions, and strict `close_notify` enforcement (EOF without `close_notify` is reported as truncated, never clean EOF). Empty client `Certificate` when requested.
- **Secret hygiene:** Entropy exclusively from Linux `getrandom` (refuses handshake on failure, error `19`), `FEAT_DIT` data-independent timing enabled before handshake, explicit key zeroization, and dead-stack scrubbing via Omega's `scrub` word.

---

## Verified Receipts & Formal Proofs

Full verification logs and checksums live in [`docs/evidence/VERIFICATION_RECEIPT.md`](docs/evidence/VERIFICATION_RECEIPT.md) and [`docs/evidence/SHA256SUMS.txt`](docs/evidence/SHA256SUMS.txt). Where every test vector originated is documented in [`tests/vectors/PROVENANCE.md`](tests/vectors/PROVENANCE.md).

| Verification Gate | Verified Result | Oracle / Scope |
|---|---|---|
| **Static ELF binary (`build/omtls`)** | **`606,596 B`** (`592.4 KiB`, `ldd: not a dynamic executable`), SHA-256 `f715a274...3a6539` | DGX Spark Linux AArch64, pinned `omc` (`PIN`) |
| **Machine-code constant-time scan (`ctscan`)** | **`87,660` AArch64 words: `condbr=0`, `div=0`, `regmem=0`, `indirect=0`** + `ctmut` killed (`condbr=4`, `regmem=2`, `indirect=1`) | `build/gate` over `units/ctcore.list` |
| **Quickstart gate (`tests/GATE.fast`, `38 s`)** | **`11/11` steps PASS, `4/4` mutants KILLED** (pincheck, `omtls`, `ctscan`, RFC 8448 replay, 27-case hostile server, TLS mutants) | `sh scripts/quickstart.sh` on DGX Spark |
| **Full cryptographic & X.509 gate (`tests/GATE`, `309 s`)** | **`88/88` steps PASS, `57/57` mutants KILLED** (NIST CAVP SHA-2/AES-GCM/ECDSA, RFC 4231/5869/7748/8439/8448, Wycheproof, 266/266 X.509 cases, 27-case hostile server) | `sh scripts/quickstart.sh --full` on DGX Spark |
| **OpenSSL `s_server` oracle (`drv_interop`)** | **`6/6` PASS** across both suites (`0x1303`, `0x1301`), RSA + ECDSA chains, and TLS 1.2 (`alert=70`) / P-256-only (`alert=40`) refusals (oracle only, never linked) | `build/boot drv_interop && build/drv_interop tests/fixtures/srv /usr/bin/openssl` on DGX Spark |
| **Live TLS 1.3 handshake (`interplane.io:443`)** | **`HTTP/1.1 200 OK`** (`suite=0x1303`, `scheme=0x0403`, `Server: omega-edge-v3`, pure-OM-2 client to pure-OM-2 edge) | `build/omtls interplane.io 443` on DGX Spark |
| **Static `.om` hazard audit** | **`0` blocked hazards** (`zeon_retry_trap=0`, `unbounded_while=0`, `nested_new=0`, `long_ident=0`, `call_cycles=0`) across `53` `.om` files (6 advisory items from `export fn` / OM-2 `abstract` / `fresh` syntax in multi-file units) | `omega-harness/scripts/check-omega-inspector.sh --repo .` |
| **Lean 4 formal models (`proofs/Omtls.lean`)** | **`15/15` theorems** (`11` positive invariants + `4/4` broken-model negative controls refuted), `0 sorry`, `0 native_decide`, `axioms: [propext, Classical.choice, Quot.sound]` (`4/15` axiom-free `[]`) | `lean -DwarningAsError=true proofs/Omtls.lean` (Lean 4.32.2 & 4.36.0) |
| **Sibling Pi 5 Server / L4 SNI Edge (`omega-edge`)** | `581 KiB` total ELFs; `3,312.6 RPS`, `290.5 ms` p99, `12.96 MiB` RAM (120s soak, `0` errors) vs `nginx/1.28.3` (`2,442.0 RPS`, `665.5 ms` p99, `58.77 MiB`) | Separate sibling repo [`omega-edge`](https://github.com/drakestapleton/omega-edge), Paper [`10.5281/zenodo.24730300`](https://zenodo.org/records/24730300) |

Verify the Lean 4 models locally:

```sh
lean -DwarningAsError=true proofs/Omtls.lean
```

---

## Limits

| Resource | Limit | Reason |
|---|---|---|
| Record | `2^14` plaintext, `2^14 + 256` protected | RFC 8446 wire limits |
| Handshake message | `2^24 - 1` bytes | 24-bit handshake length field |
| Single certificate entry | `1 MiB` (refused above: error `24`) | Stack-allocated X.509 buffer (zero heap allocation) |
| RSA modulus | `16,384` bits | Fixed stack bignum limb arrays |
| Trust store + presented chain | `16 MiB - 64 KiB` | X.509 store capacity; larger stores refused, never truncated |
| Certificate path search | `1,000,000` candidate examinations | Bounds untrusted cross-certificate graphs |
| Network operation deadline | `30 s` per handshake / read / write | Liveness against stalled peers (`ot_tl_deadline`) |

---

## What It Is Not (Honest Boundaries)

- **Not audited by an external cryptographer.** First audit targets: the non-core wrappers (`src/aead.om`, `src/gcm.om`, `src/x25519.om`, `src/tls.om`), bitsliced AES/GHASH (`src/ct/aes.om`), X25519 field bounds (`src/ct/x25.om`), RSA/ECDSA verification (`src/rsa.om`, `src/ec.om`, `src/bn.om`), X.509 path builder (`src/x509.om`), and handshake state machine (`src/tls.om`).
- **Client only in this repo:** Not a TLS server or L4 SNI reverse proxy — for the pure-Omega TLS 1.3 server and L4 SNI router, see sibling repo [`omega-edge`](https://interplane.io/drakestapleton/omega-edge).
- **Linux AArch64 only:** Requires Linux `getrandom`, `close_range`, and AArch64 `FEAT_DIT` (tested on DGX Spark Grace AArch64). Not ported to macOS Mach-O or Windows.
- **Protocol scope:** No session resumption, no 0-RTT, no PSK, no client certificates, no `HelloRetryRequest`, no `TLS_AES_256_GCM_SHA384`, no P-256/P-384 ECDHE key shares, no OCSP/CRLs/Certificate Transparency, IPv4 only.
- **Cipher speed:** Bitsliced constant-time AES-GCM runs at ~7 MB/s; ChaCha20-Poly1305 runs at ~170 MB/s on Spark Grace.
- **Memory pinning:** Omega has no `mlock`/core-dump suppression primitive; `scrub` zeros dead stack frames and registers within its reach.
- **Test keys:** `tests/fixtures/` holds disposable test private keys only.
- **Formal proof scope:** `proofs/Omtls.lean` proves properties of Lean 4 models of `src/tls.om`, not formal compiler-equivalence to AArch64 machine code (which is tested by RFC 8448 replay, `ctscan`, and the 57-mutant gate).

---

## Repositories & License

- **Canonical Forge (Interplane):** [`https://interplane.io/drakestapleton/omtls`](https://interplane.io/drakestapleton/omtls) (`https://interplane.io/drakestapleton/omtls.git`)
- **Public Mirror (GitHub):** `https://github.com/drakestapleton/omtls`
- **License:** [MIT License](LICENSE) for first-party software and bundled documentation — see [`NOTICE`](NOTICE). `vendor/omega-mcp/sha256-om2.om` is copied unchanged from `omega-mcp` under its original terms (see `NOTICE`).
