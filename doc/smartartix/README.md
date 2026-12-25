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

## DDR3 (512 MB) in the Ibex system

Target `synth_smartartix_ddr3` (top `rtl/fpga/top_smartartix_ddr3.sv`) maps the DDR3 at
`0x40000000`–`0x5FFFFFFF` (`DDR3_BASE`/`DDR3_SIZE` in `sw/common/demo_system_regs.h`). The CPU
reaches it with ordinary loads/stores (8/16/32-bit); **code still runs from the 128 KiB BRAM**
(instruction fetch does not use the bus), the DDR3 is for data (buffers, frame buffers, large arrays).

- `rtl/fpga/ddr3/ddr3_bridge.sv`: bus (50 MHz, 32-bit) → MIG app interface (ui_clk, 128-bit); toggle
  handshakes cross the clocks, byte writes use `app_wdf_mask`. Accesses block until calibration is done.
- `rtl/fpga/ddr3/mig.prj` + `create_mig_ip.tcl`: the MIG IP is created by the generated Vivado script
  (settings and DDR3 pinout from the HelloFPGA reference design, MT41K256M16, 400 MHz).
- `bus.sv` change: the response route is now held until the response arrives, so a device may answer
  many cycles after the request (only one outstanding access to a slow device; the core never has more).
- `ibex_demo_system` got an `ext_*` port group for the `0x40000000` window; other boards tie it off.
- `gp_i[2]` = DDR3 calibration done (`read_gpio(GPIO_IN) & 4`).
- Speed: a 32-bit access takes tens of CPU cycles (cdc + MIG); use it for bulk data, not hot loops.

Build (Linux), then copy to Windows and run `build_ibex.bat` as usual:

    DEMO=smartartix_ddr3_test TARGET=smartartix_ddr3 util/make_windows_pkg.sh

`sw/c/demo/smartartix_ddr3_test/main.c` writes/reads patterns (word, byte/half-word, a sweep over the
whole 512 MiB, last word) and prints the result on UART2; LED2 = pass. `dv/ddr3_bridge/run.sh`
simulates the bridge + bus against a behavioural MIG model (needs Verilator).

Not yet built in Vivado / tested on the board. The first thing to check is the MIG IP creation
(`create_mig_ip.tcl`) and the clock-group constraint in `data/pins_smartartix_ddr3.xdc`.
