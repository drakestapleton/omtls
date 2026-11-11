# Dependencies

omtls is seeded Omega: `src/*.om`, `src/ct/*.om`, `tests/**/*.om`, `tools/*.om`. At run time the product is one
static AArch64 Linux executable (or library source compiled into one) that makes system calls only through
Omega host words. It starts no other program.

| What | Pin / version | Used for |
|---|---|---|
| omc (omega-mv `seed/out/omc`) | `PIN` (the one place: omega-mv commit and omc sha256) | the only compiler; `build/gate` refuses any other |
| `vendor/omega-mcp/sha256-om2.om` | omega-mcp 3c554d16, unchanged (NOTICE) | SHA-256 |
| Linux AArch64 | kernel with getrandom, close_range; CPU with FEAT_DIT | run time |

Used by the tests only, never linked and never in the product:

| What | Version seen | Used for |
|---|---|---|
| `/usr/bin/openssl` | OpenSSL 3.0.13 | `tests/drv/interop.om` runs `s_server` as a verification oracle; fixtures were made with it once (`tests/fixtures/srv/MAKE.md`, PROVENANCE) |
| `/usr/bin/git` | any | the gate's `pincheck` step lists tracked files with `git ls-files` |
| Lean 4 | 4.35.0 | checks `proofs/Omtls.lean` (models only) |

Build glue: none. `tools/boot.om` is the one program compiled by hand (`./omc < tools/boot.om > build/boot`); it
builds every other unit.
