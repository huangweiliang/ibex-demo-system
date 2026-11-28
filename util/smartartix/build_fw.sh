#!/usr/bin/env bash
# Linux/macOS counterpart of build_fw.bat: build fw/app/main.c into the .vmem
# used by the Vivado project.
# Needs a RISC-V GCC (PREFIX below) on PATH, or set TOOLCHAIN_BIN to its bin dir.
#   PREFIX=riscv32-unknown-elf-   lowRISC toolchain (GCC 10, ARCH=rv32imc)
#   PREFIX=riscv-none-elf-        xPack toolchain (GCC 12+, ARCH=rv32imc_zicsr)
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
[ -n "${TOOLCHAIN_BIN:-}" ] && export PATH="$TOOLCHAIN_BIN:$PATH"

# Auto-detect the prefix unless given
if [ -z "${PREFIX:-}" ]; then
  for p in riscv32-unknown-elf- riscv-none-elf-; do
    command -v "${p}gcc" >/dev/null 2>&1 && PREFIX=$p && break
  done
fi
: "${PREFIX:?no RISC-V gcc found on PATH (set TOOLCHAIN_BIN or PREFIX)}"
if [ -z "${ARCH:-}" ]; then
  case "$PREFIX" in riscv-none-elf-) ARCH=rv32imc_zicsr ;; *) ARCH=rv32imc ;; esac
fi

# Runs from the windows_pkg layout (fw/ next to this script); the repo itself is
# built by util/make_windows_pkg.sh
FW="$HERE/fw"; ROOT="$HERE/ibex-demo-system"
[ -d "$FW" ] || { echo "ERROR: $FW not found (run from windows_pkg)" >&2; exit 1; }

NAME=smartartix_hello
OUTDIR="$ROOT/sw/c/build/demo/$NAME"
mkdir -p "$OUTDIR"

"${PREFIX}gcc" -march="$ARCH" -mabi=ilp32 -mcmodel=medany -Wall -O2 -fvisibility=hidden \
  -ffreestanding -nostartfiles -T "$FW/link.ld" -I "$FW/common" \
  "$FW/common/crt0.S" "$FW/common/demo_system.c" "$FW/common/uart.c" "$FW/common/timer.c" \
  "$FW/common/gpio.c" "$FW/common/pwm.c" "$FW/common/spi.c" "$FW/app/main.c" \
  -o "$OUTDIR/$NAME.elf"

"${PREFIX}objcopy" -O binary "$OUTDIR/$NAME.elf" "$OUTDIR/$NAME.bin"
"${PREFIX}size" "$OUTDIR/$NAME.elf"
python3 "$FW/util/bin2vmem.py" "$OUTDIR/$NAME.bin" "$OUTDIR/$NAME.vmem"
echo "OK: $OUTDIR/$NAME.vmem"
echo "Next: re-synthesize (build_ibex.bat on Windows, or fusesoc on Linux), then program the board."
