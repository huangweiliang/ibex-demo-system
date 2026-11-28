# Run once after a full build: exports the RAM location map (.mmi) used by updatemem.
# vivado -mode batch -source make_mmi.tcl -tclargs <project.xpr> <out.mmi>
set xpr [lindex $argv 0]
set out [lindex $argv 1]
open_project $xpr
open_run impl_1
write_mem_info -force $out
puts "MMI written: $out"
