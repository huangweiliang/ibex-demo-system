# vivado -mode batch -source program_bit.tcl -tclargs <file.bit>
open_hw
connect_hw_server
open_hw_target
set dev [lindex [get_hw_devices xc7a50t_0] 0]
current_hw_device $dev
set_property PROGRAM.FILE [lindex $argv 0] $dev
program_hw_devices $dev
puts "Programmed [lindex $argv 0]"
close_hw_target
