# Smart Artix working example

- `smartartix_windows_pkg.zip`: the generated Windows package that was built with Vivado 2018.3 and
  verified on the board (LEDs alternate, UART prints ticks). Unzip to a path without spaces, then run
  `build_ibex.bat` (set the Vivado path inside it first). Regenerate it with `util/make_windows_pkg.sh`.
- `requirements-frozen.txt`: the Python package versions used for FuseSoC on Linux.

Large tool archives (over GitHub's 100 MB file limit) are attached to the
[`smartartix-tools-v1` release](../../../../releases/tag/smartartix-tools-v1):

- `lowrisc-toolchain-rv32imcb-20220524-1.tar.xz`: RISC-V GCC 10.2 (`riscv32-unknown-elf-*`).
  `tar -xJf ... -C tools/` then `export PATH=$PWD/tools/lowrisc-toolchain/bin:$PATH`.
- `fusesoc_wheelhouse.tar.gz`: offline wheels for FuseSoC. `python3 -m venv tools/fsvenv &&
  tools/fsvenv/bin/pip install --no-index --find-links wheelhouse -r python-requirements.txt`
  (extract the archive first; the wheels target Linux x86-64 / the Python version used here).
- `smartartix_windows_pkg.zip`: same package as above.
