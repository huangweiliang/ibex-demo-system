@echo off
REM Run once after build_ibex.bat: exports ibex.mmi (RAM map) for reload_bit.bat.
set PATH=C:\Xilinx\Vivado\2018.3\bin;%PATH%
set PROJ=%~dp0ibex-demo-system\build\lowrisc_ibex_demo_system_0\synth_smartartix-vivado
cd /d "%PROJ%"
call vivado -notrace -mode batch -source "%~dp0make_mmi.tcl" -tclargs lowrisc_ibex_demo_system_0.xpr "%PROJ:\=/%/ibex.mmi"
