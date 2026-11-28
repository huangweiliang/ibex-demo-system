# Smart Artix (XC7A50T) port

- `util/make_windows_pkg.sh [OUT]` generates the Windows package (firmware, FuseSoC-generated
  Vivado scripts, `build_ibex.bat`, `build_fw.bat`). It needs `fusesoc` and a RISC-V GCC on PATH.
- Copy the output to Windows (path without spaces), run `build_fw.bat` (optional, after editing
  `fw\app\main.c`), then `build_ibex.bat` with Vivado 2018.3.
- Full walkthrough (Chinese): [IBEX_SMART_ARTIX_GUIDE.html](IBEX_SMART_ARTIX_GUIDE.html)
- Beginner Verilog + code-reading book (Chinese): [book/README.md](book/README.md) (renders on GitHub) / [index.html](book/index.html)

## Quick firmware reload with updatemem (no re-synthesis, recommended)

Patches the program inside the existing bitstream (seconds instead of a full build).

1. Once, after `build_ibex.bat`: run `make_mmi.bat` (writes `ibex.mmi`, the RAM location map).
2. After every C change: `reload_bit.bat` (builds firmware, `bin2mem.py`, `updatemem`,
   then programs `ibex_new.bit`). `reload_bit.bat noprogram` only makes the bitstream.
3. If the board runs but the program misbehaves, the .mem word/byte order may be wrong:
   `set MEMOPT=--bytes` and retry.

Not yet tested with Vivado 2018.3 on the real board (the .mmi format and `-proc dummy`
are assumed from the Vivado documentation).

## Alternative: quick firmware reload over JTAG (OpenOCD)

The Ibex debug module is on the FPGA's own JTAG chain (BSCANE2), reachable through the
board's FT2232HL channel A, so OpenOCD can load a new program into the running CPU.

1. Program the Ibex bitstream once (Vivado), then **close Hardware Manager**.
2. Windows only: with [Zadig](https://zadig.akeo.ie/) install the *WinUSB* driver on
   *Dual RS232-HS (Interface 0)* only (interface 1 is the UART, leave it alone).
   To use Vivado again, restore the FTDI driver in Device Manager.
3. Put xPack OpenOCD (release `smartartix-tools-v1`) on PATH.
4. `reload_fw.bat` (Windows) or `./reload_fw.sh` (Linux): builds the firmware, loads the ELF
   into RAM at 0x00100000, verifies, and resumes at the entry point 0x00100080.
   `reload_fw.bat skipbuild` only reloads. `util/smartartix-openocd-cfg.tcl` can also be
   used with GDB (`openocd -f ...`, then `target extended-remote :3333`).

Not yet tested on the real board.
