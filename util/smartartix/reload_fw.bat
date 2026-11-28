@echo off
REM Quick reload: build the firmware and load it into the RUNNING Ibex over JTAG (OpenOCD),
REM no re-synthesis. The FPGA must already be configured with the Ibex bitstream.
REM Needs: openocd on PATH (xPack OpenOCD, see GUIDE) + the WinUSB driver on FT2232 interface A
REM        (Zadig). Close Vivado Hardware Manager first; it also uses this JTAG.
REM Usage: reload_fw.bat [skipbuild]
setlocal
set ELF=%~dp0ibex-demo-system\sw\c\build\demo\smartartix_hello\smartartix_hello.elf
set CFG=%~dp0smartartix-openocd-cfg.tcl

if /i not "%1"=="skipbuild" call "%~dp0build_fw.bat" || exit /b 1
where openocd >nul 2>&1 || (echo ERROR: openocd not found on PATH & exit /b 1)

REM OpenOCD wants forward slashes
set ELF_T=%ELF:\=/%
set CFG_T=%CFG:\=/%

REM 0x00100080 = RAM start + reset vector offset (_entry_point in link.ld)
openocd -f "%CFG_T%" -c "load_image {%ELF_T%}" -c "verify_image {%ELF_T%}" -c "resume 0x00100080" -c "shutdown"
