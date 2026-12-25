# vivado -mode batch -source scripts/program.tcl -tclargs <file.bit>
# Finds the Arty A7-100T on any connected JTAG cable; waits up to 60 s for it to appear.
open_hw_manager
connect_hw_server
set dev ""
for {set i 0} {$i < 30 && $dev eq ""} {incr i} {
    catch {refresh_hw_server}
    foreach t [get_hw_targets -quiet] {
        if {[catch {current_hw_target $t; open_hw_target}]} continue
        set dev [lindex [get_hw_devices -quiet xc7a100t*] 0]
        if {$dev ne ""} break
        close_hw_target
    }
    if {$dev eq ""} { puts "Waiting for the board (plug in USB J10)..."; after 2000 }
}
if {$dev eq ""} {
    puts "ERROR: no xc7a100t found. Check: data USB cable, 'lsusb | grep 0403', Vivado cable drivers, no other Vivado open."
    exit 1
}
current_hw_device $dev
set_property PROGRAM.FILE [file normalize [lindex $argv 0]] $dev
program_hw_devices $dev
close_hw_manager
