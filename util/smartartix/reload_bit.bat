@echo off
REM Quick reload WITHOUT re-synthesis: rebuild the firmware, patch the RAM contents inside
REM the existing bitstream (updatemem), then program the board.
REM Prerequisite (once, after build_ibex.bat): run make_mmi.bat to create ibex.mmi.
REM Usage: reload_bit.bat [noprogram]
setlocal
set PATH=C:\Xilinx\Vivado\2018.3\bin;%PATH%
set PROJ=%~dp0ibex-demo-system\build\lowrisc_ibex_demo_system_0\synth_smartartix-vivado
set BIN=%~dp0ibex-demo-system\sw\c\build\demo\smartartix_hello\smartartix_hello.bin
set MMI=%PROJ%\ibex.mmi
set BIT_IN=%PROJ%\lowrisc_ibex_demo_system_0.bit
set BIT_OUT=%PROJ%\ibex_new.bit

if not exist "%MMI%" (echo ERROR: %MMI% missing - run make_mmi.bat first & exit /b 1)
if not exist "%BIT_IN%" (echo ERROR: %BIT_IN% missing - run build_ibex.bat first & exit /b 1)

call "%~dp0build_fw.bat" || exit /b 1
where py >nul 2>&1 && (set PY=py) || (set PY=python)
REM set MEMOPT=--bytes if the program does not run after loading
%PY% "%~dp0bin2mem.py" "%BIN%" "%PROJ%\fw.mem" "%MMI%" %MEMOPT% || exit /b 1

call updatemem -force -meminfo "%MMI%" -data "%PROJ%\fw.mem" -bit "%BIT_IN%" -proc dummy -out "%BIT_OUT%" || exit /b 1
echo Patched bitstream: %BIT_OUT%
if /i "%1"=="noprogram" exit /b 0
call vivado -notrace -mode batch -source "%~dp0program_bit.tcl" -tclargs "%BIT_OUT:\=/%"
