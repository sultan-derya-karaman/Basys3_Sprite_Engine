# create_project.tcl
#
# Regenerates the Vivado project from source control. The project itself is
# disposable (see .gitignore) - src/, tb/, and constraints/ are the single
# source of truth. Run from the Vivado Tcl console or in batch mode:
#
#   vivado -mode batch -source create_project.tcl
#
# or from the Vivado GUI: Tools -> Run Tcl Script...

set origin_dir [file dirname [info script]]
set proj_name  "Basys3_Sprite_Engine"
set proj_dir   "$origin_dir/vivado_project"
set part       "xc7a35tcpg236-1"

create_project $proj_name $proj_dir -part $part -force

add_files -norecurse [glob -nocomplain "$origin_dir/src/*.vhd"]
add_files -fileset constrs_1 -norecurse [glob -nocomplain "$origin_dir/constraints/*.xdc"]
add_files -fileset sim_1 -norecurse [glob -nocomplain "$origin_dir/tb/*.vhd"]

set_property top basys3_top [current_fileset]
set_property top clock_divider_tb [get_filesets sim_1]

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts "Project '$proj_name' created at $proj_dir for part $part."
puts "Default simulation top is clock_divider_tb."
puts "To simulate basys3_top_tb instead, run:"
puts {  set_property top basys3_top_tb [get_filesets sim_1]}
