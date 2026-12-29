# Tao du an Brick Breaker tren FPGA - Vivado 2022.2
# Chay lenh sau trong Tcl Console cua Vivado:
# source {duong/dan/Brick-Breaker-FPGA/scripts/create_project.tcl}

set script_dir [file dirname [file normalize [info script]]]
set repo_dir [file normalize [file join $script_dir ..]]
set build_dir [file join $repo_dir build]
set project_name Brick_Breaker

set rtl_files [lsort [glob -nocomplain -directory [file join $repo_dir rtl] *.v]]
set tb_files [lsort [glob -nocomplain -directory [file join $repo_dir tb] *.v]]
set xdc_file [file join $repo_dir constrs brick_breaker.xdc]

if {[llength $rtl_files] == 0} {
    error "No Verilog files found in rtl/."
}
if {[llength $tb_files] == 0} {
    error "No Verilog testbenches found in tb/."
}
if {![file isfile $xdc_file]} {
    error "Missing constraint file: $xdc_file"
}
if {[file exists [file join $build_dir ${project_name}.xpr]]} {
    error "Project already exists in build/. Open the existing project instead."
}

create_project $project_name $build_dir -part xc7a35ticsg324-1L
set_property target_language Verilog [current_project]

add_files -norecurse -fileset sources_1 $rtl_files
add_files -norecurse -fileset constrs_1 $xdc_file
add_files -norecurse -fileset sim_1 $tb_files

set_property top brick_breaker_top [get_filesets sources_1]
set_property top tb_brick_breaker [get_filesets sim_1]

update_compile_order -fileset sources_1
update_compile_order -fileset sim_1

puts "Project created: [file join $build_dir ${project_name}.xpr]"
puts "RTL top: brick_breaker_top"
puts "Simulation top: tb_brick_breaker"
puts "Next: Run Synthesis, Run Implementation, Generate Bitstream."
