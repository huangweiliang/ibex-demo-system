# Non-DDR pins (the DDR3 pins come from ddr3_pins.ucf via the MIG wizard)
set_property PACKAGE_PIN Y18 [get_ports sys_clk]
set_property IOSTANDARD LVCMOS33 [get_ports sys_clk]
create_clock -period 20.000 -name sys_clk -waveform {0.000 10.000} [get_ports sys_clk]

# KEY3, active low
set_property PACKAGE_PIN T20 [get_ports rst_n]
set_property IOSTANDARD LVCMOS33 [get_ports rst_n]

# LED1 = error, LED2 = init_calib_complete
set_property PACKAGE_PIN R17 [get_ports error]
set_property IOSTANDARD LVCMOS33 [get_ports error]
set_property PACKAGE_PIN P16 [get_ports init_calib_complete]
set_property IOSTANDARD LVCMOS33 [get_ports init_calib_complete]
