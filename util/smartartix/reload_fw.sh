#!/usr/bin/env bash
# Linux counterpart of reload_fw.bat: build the firmware and load it into the RUNNING
# Ibex over JTAG with OpenOCD (no re-synthesis).
# Usage: ./reload_fw.sh [skipbuild]     (openocd on PATH or OPENOCD=/path/to/openocd)
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OPENOCD="${OPENOCD:-openocd}"
ELF="$HERE/ibex-demo-system/sw/c/build/demo/smartartix_hello/smartartix_hello.elf"
CFG="$HERE/smartartix-openocd-cfg.tcl"

[ "${1:-}" = skipbuild ] || "$HERE/build_fw.sh"
# 0x00100080 = RAM start + reset vector offset (_entry_point in link.ld)
"$OPENOCD" -f "$CFG" -c "load_image {$ELF}" -c "verify_image {$ELF}" \
  -c "resume 0x00100080" -c "shutdown"
