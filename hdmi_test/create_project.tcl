# Vivado 2018.3:  vivado -mode batch -source create_project.tcl   (or Tools > Run Tcl Script)
# Set env HDMI_BUILD=1 to also run implementation and write the bitstream.
set here [file dirname [file normalize [info script]]]
create_project -force hdmi_test $here/build -part xc7a50tfgg484-2

add_files [glob $here/rgb2dvi/*.vhd]
add_files [list $here/color_bar.sv $here/hdmi_test_top.sv]
set_property file_type SystemVerilog [get_files {color_bar.sv hdmi_test_top.sv}]
add_files -fileset constrs_1 [list $here/hdmi_test.xdc $here/rgb2dvi/rgb2dvi.xdc]
# rgb2dvi.xdc uses hierarchical cell patterns, apply it after the main XDC
set_property PROCESSING_ORDER LATE [get_files rgb2dvi.xdc]
set_property top hdmi_test_top [current_fileset]

if {[info exists ::env(HDMI_BUILD)] && $::env(HDMI_BUILD)} {
  launch_runs impl_1 -to_step write_bitstream -jobs 4
  wait_on_run impl_1
}
