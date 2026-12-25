## Extra constraints for top_smartartix_ddr3 (DDR3 pins and timing come from the MIG IP).
## The 50 MHz system clock and the MIG ui_clk are unrelated for the bridge: it crosses with
## toggle handshakes, so the two clock domains are cut from each other.
set_clock_groups -asynchronous \
  -group [get_clocks -of_objects [get_nets clk_sys]] \
  -group [get_clocks -of_objects [get_nets ui_clk]]
