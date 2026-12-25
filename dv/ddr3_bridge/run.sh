#!/bin/bash
# Simulates ddr3_bridge + bus.sv against a behavioural MIG model.
set -e
cd "$(dirname "$0")/../.."
VERILATOR=${VERILATOR:-verilator}
$VERILATOR --binary --timing -Wno-fatal -Wno-lint -Wno-style --top-module tb \
  -Mdir /tmp/ddr3_bridge_obj vendor/lowrisc_ibex/shared/rtl/bus.sv \
  rtl/fpga/ddr3/ddr3_bridge.sv dv/ddr3_bridge/tb_ddr3_bridge.sv >/tmp/ddr3_bridge_build.log 2>&1 || { tail -30 /tmp/ddr3_bridge_build.log; exit 1; }
/tmp/ddr3_bridge_obj/Vtb
