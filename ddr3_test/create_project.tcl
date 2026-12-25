# Vivado 2018.3:  vivado -mode batch -source create_project.tcl   (or Tools > Run Tcl Script)
# Creates the project, sources, constraints and the Clocking Wizard IP.
# The MIG IP is added by hand afterwards, see README.md.
set here [file dirname [file normalize [info script]]]
create_project -force ddr3_test $here/build -part xc7a50tfgg484-2

add_files [list $here/mem_burst.v $here/mem_test.v $here/ddr3_test_top.v]
add_files -fileset constrs_1 $here/ddr3_test.xdc
set_property top ddr3_test_top [current_fileset]

create_ip -name clk_wiz -vendor xilinx.com -library ip -module_name clk_wiz_0
set_property -dict [list \
  CONFIG.PRIM_IN_FREQ {50.000} \
  CONFIG.CLKOUT1_REQUESTED_OUT_FREQ {200.000} \
  CONFIG.USE_LOCKED {false} \
  CONFIG.USE_RESET {true} \
  CONFIG.RESET_TYPE {ACTIVE_LOW} \
  CONFIG.RESET_PORT {resetn}] [get_ips clk_wiz_0]
generate_target all [get_ips clk_wiz_0]

# MIG with the settings and pinout of the HelloFPGA reference design (mig.prj, taken from their project)
create_ip -name mig_7series -vendor xilinx.com -library ip -module_name mig_7series_0
set_property -dict [list CONFIG.XML_INPUT_FILE $here/mig.prj CONFIG.RESET_BOARD_INTERFACE {Custom} \
  CONFIG.MIG_DONT_TOUCH_PARAM {Custom} CONFIG.BOARD_MIG_PARAM {Custom}] [get_ips mig_7series_0]
generate_target all [get_ips mig_7series_0]
puts "Done. Run synthesis/implementation/bitstream. (If the MIG creation failed, add it by hand: README.md step 2.)"
