# Creates the MIG 7-series IP (DDR3, MT41K256M16, 400 MHz) in the current Vivado project.
# The memory settings and the fixed DDR3 pinout are in mig.prj (HelloFPGA Smart Artix reference design).
set here [file dirname [file normalize [info script]]]
create_ip -name mig_7series -vendor xilinx.com -library ip -module_name mig_7series_0
set_property -dict [list \
  CONFIG.XML_INPUT_FILE   [file join $here mig.prj] \
  CONFIG.RESET_BOARD_INTERFACE {Custom} \
  CONFIG.MIG_DONT_TOUCH_PARAM  {Custom} \
  CONFIG.BOARD_MIG_PARAM       {Custom}] [get_ips mig_7series_0]
generate_target all [get_ips mig_7series_0]
