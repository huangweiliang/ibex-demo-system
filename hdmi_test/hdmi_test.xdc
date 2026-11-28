# Smart Artix HDMI TX test (pins match the HelloFPGA experiment 12 and the schematic)
set_property PACKAGE_PIN Y18 [get_ports clk_50m]
set_property IOSTANDARD LVCMOS33 [get_ports clk_50m]
create_clock -period 20.000 -name clk_50m [get_ports clk_50m]

# Only the P pins are listed; Vivado assigns the N pin of each pair
set_property PACKAGE_PIN C14 [get_ports {TMDS_DATA_p[0]}]
set_property PACKAGE_PIN C13 [get_ports {TMDS_DATA_p[1]}]
set_property PACKAGE_PIN E13 [get_ports {TMDS_DATA_p[2]}]
set_property PACKAGE_PIN D17 [get_ports TMDS_CLK_p]
set_property IOSTANDARD TMDS_33 [get_ports {TMDS_DATA_p[*] TMDS_DATA_n[*] TMDS_CLK_p TMDS_CLK_n}]
