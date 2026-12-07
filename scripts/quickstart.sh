#!/bin/sh
# SPDX-License-Identifier: Apache-2.0 WITH LLVM-exception
# 30-second quickstart build & verification script for omtls (Linux AArch64).
# Usage:
#   sh scripts/quickstart.sh          # builds omtls + runs 10-second fast gate (ctscan, RFC 8448, 27-case hostile server, TLS mutants)
#   sh scripts/quickstart.sh --full   # builds omtls + runs complete 88-step / 57-mutant cryptographic & X.509 gate
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

OS="$(uname -s)"
ARCH="$(uname -m)"
if [ "$OS" != "Linux" ] || [ "$ARCH" != "aarch64" ]; then
  echo "note: omtls builds and runs natively on Linux AArch64 (kernel getrandom/close_range + FEAT_DIT)." >&2
  echo "      Current host is $OS/$ARCH. Run this script on Linux AArch64 (e.g., DGX Spark or an ARM64 Linux VM/container)." >&2
  exit 2
fi

if [ ! -x ./omc ]; then
  if [ -n "${OMC:-}" ] && [ -x "$OMC" ]; then
    cp "$OMC" ./omc
    chmod 755 ./omc
  else
    PIN_REV="$(awk '/^omega-mv /{print $2}' PIN)"
    echo "error: ./omc not found." >&2
    echo "Copy the pinned omega-mv seed/out/omc (commit listed in PIN) to ./omc or pass OMC=/path/to/omc:" >&2
    echo "  git --git-dir /path/to/omega-mv.git cat-file blob ${PIN_REV}:seed/out/omc > omc && chmod 755 omc" >&2
    exit 2
  fi
fi

mkdir -p build
./omc < tools/boot.om > build/boot
chmod 755 build/boot
build/boot gate

if [ "${1:-}" = "--full" ]; then
  echo "Running full 88-step omtls gate (NIST CAVP, Wycheproof, X.509, RFC 8448, hostile server, 57 mutants)..."
  build/gate tests/GATE
else
  echo "Running 10-second quickstart gate (pincheck, omtls, ctscan, RFC 8448, 27-case hostile server, core TLS mutants)..."
  build/gate tests/GATE.fast
  echo "Run 'sh scripts/quickstart.sh --full' (or 'build/gate') for the complete 88-step / 57-mutant cryptographic suite."
fi
