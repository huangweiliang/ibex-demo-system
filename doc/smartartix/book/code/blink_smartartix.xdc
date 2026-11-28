## Constraints for blink_top on HelloFPGA Smart Artix (same pins as the Ibex port)
set_property CFGBVS VCCO [current_design]
set_property CONFIG_VOLTAGE 3.3 [current_design]

set_property -dict { PACKAGE_PIN Y18 IOSTANDARD LVCMOS33 } [get_ports { IO_CLK }]
create_clock -add -name sys_clk_pin -period 20.00 -waveform {0 10} [get_ports { IO_CLK }]
set_property -dict { PACKAGE_PIN T20 IOSTANDARD LVCMOS33 } [get_ports { IO_RST_N }]
set_property -dict { PACKAGE_PIN R17 IOSTANDARD LVCMOS33 } [get_ports { LED[0] }]
set_property -dict { PACKAGE_PIN P16 IOSTANDARD LVCMOS33 } [get_ports { LED[1] }]
