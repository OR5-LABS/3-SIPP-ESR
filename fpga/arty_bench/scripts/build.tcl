# vivado -mode batch -source scripts/build.tcl -tclargs <firmware.mem> [CLK_MHZ] [tag]
lassign $argv mem mhz tag
if {$mhz eq ""} { set mhz 20 }
set root [file normalize [file join [file dirname [info script]] ..]]
set repo [file normalize $root/../..]
set out  $root/build/${mhz}MHz$tag
file mkdir $out
file copy -force [file normalize $mem] $out/firmware.mem
cd $out
# Read copies of the core RTL without `default_nettype lines: Vivado rejects
# untyped ports under `default_nettype none.
set src $out/rtl
file mkdir $src
set fl [open $root/files.f]
set rtl [split [string trim [read $fl]] "\n"]
close $fl
foreach f $rtl {
    set in [open $repo/$f]; set text [read $in]; close $in
    regsub -all -line {^`default_nettype.*$} $text {} text
    set o [open $src/[file tail $f] w]; puts -nonewline $o $text; close $o
}
foreach f $rtl { read_verilog -sv $src/[file tail $f] }
read_verilog -sv $root/rtl/arty_soc.sv $root/rtl/arty_top.sv
read_xdc $root/rtl/arty_a7_100t.xdc
read_mem $out/firmware.mem
synth_design -top arty_top -part xc7a100tcsg324-1 -include_dirs $src -generic CLK_MHZ=$mhz
opt_design -directive Explore
place_design -directive ExtraTimingOpt
phys_opt_design -directive AggressiveExplore
route_design -directive AggressiveExplore
phys_opt_design -directive AggressiveExplore
report_utilization     -file util.rpt
report_utilization     -hierarchical -file util_hier.rpt
report_timing_summary  -file timing.rpt
set wns [get_property SLACK [get_timing_paths -max_paths 1 -setup]]
puts "RESULT core=ESR clk=${mhz}MHz WNS=$wns"
if {$wns < 0} { puts "ERROR: timing not met, do not use this bitstream"; exit 1 }
write_bitstream -force core.bit
