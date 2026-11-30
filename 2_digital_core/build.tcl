# ============================================================
# Vivado build script
# Project: high castle
# Target:  Zybo Rev. B (XC7Z010)
# ============================================================

# Project configuration
set source_directory [file dirname [file normalize [info script]]]
set project_name "high_castle"
set project_part "xc7z010clg400-1"

set source_dir [file join $source_directory src]
set constraints_dir [file join $source_directory constraints]
set build_dir [file join $source_directory build]
set log_dir [file join $source_directory log]


# ============================================================
# Create log directory
# ============================================================

file mkdir $log_dir

puts "Log directory: $log_dir"

# ============================================================
# Collect VHDL files recursively
# ============================================================

proc collect_vhdl_files {directory} {
    set files {}

    foreach pattern {*.vhd *.vhdl} {
        set found [glob -nocomplain -types f -directory $directory $pattern]
        set files [concat $files $found]
    }

    foreach subdirectory [glob -nocomplain -types d -directory $directory *] {
        set files [concat $files [collect_vhdl_files $subdirectory]]
    }

    return [lsort $files]
}


# ============================================================
# Create Vivado project
# ============================================================

create_project $project_name $build_dir -part $project_part -force

set_property target_language VHDL [current_project]


# ============================================================
# Add VHDL sources
# ============================================================

set vhdl_files [collect_vhdl_files $source_dir]

if {[llength $vhdl_files] == 0} {
    error "No VHDL source files found in $source_dir"
}

puts "Found [llength $vhdl_files] VHDL source files:"

foreach source_file $vhdl_files {
    puts "  $source_file"
}

add_files -fileset sources_1 -norecurse $vhdl_files


# ============================================================
# Add constraints
# ============================================================

set constraints_file [file join $constraints_dir zybo.xdc]

if {![file exists $constraints_file]} {
    error "Constraints file not found: $constraints_file"
}

add_files -fileset constrs_1 -norecurse $constraints_file


# ============================================================
# Configure project
# ============================================================

set_property top high_castle_top [get_filesets sources_1]

update_compile_order -fileset sources_1
puts "Selected top: [get_property top [get_filesets sources_1]]"


# ============================================================
# Synthesis, implementation and bitstream generation
# ============================================================

launch_runs impl_1 -to_step write_bitstream

wait_on_run impl_1

if {[get_property PROGRESS [get_runs impl_1]] ne "100%"} {
    error "Bitstream generation failed. Inspect synthesis and implementation logs."
}


# ============================================================
# Timing analysis
# ============================================================

open_run impl_1

set timing_report [file join $build_dir timing_summary.rpt]

report_timing_summary -delay_type min_max -report_unconstrained -file $timing_report

# Retrieve worst setup and hold paths
set setup_paths [get_timing_paths -delay_type max -max_paths 1]
set hold_paths  [get_timing_paths -delay_type min -max_paths 1]

set timing_failed 0

# puts ""
# puts "============================================"
# puts " TIMING ANALYSIS"
# puts "============================================"

# if {[llength $setup_paths] > 0} {
#     set setup_slack [get_property SLACK [lindex $setup_paths 0]]
#     puts "Worst setup slack: $setup_slack ns"

#     if {$setup_slack < 0} {
#         puts "ERROR: Setup timing violation!"
#         set timing_failed 1
#     }
# } else {
#     puts "No setup timing paths found."
# }

# if {[llength $hold_paths] > 0} {
#     set hold_slack [get_property SLACK [lindex $hold_paths 0]]
#     puts "Worst hold slack: $hold_slack ns"

#     if {$hold_slack < 0} {
#         puts "ERROR: Hold timing violation!"
#         set timing_failed 1
#     }
# } else {
#     puts "No hold timing paths found."
# }

# puts "============================================"

# if {$timing_failed} {
#     error "Timing failed. Inspect $timing_report"
# }


# ============================================================
# Timing analysis
# ============================================================

open_run impl_1

set timing_report [file join $build_dir timing_summary.rpt]

report_timing_summary -delay_type min_max -report_unconstrained -file $timing_report

# Retrieve timing paths
set setup_paths [get_timing_paths -delay_type max -max_paths 1]
set hold_paths  [get_timing_paths -delay_type min -max_paths 1]

puts ""
puts "============================================"
puts " TIMING ANALYSIS"
puts "============================================"

set timing_failed 0
set valid_timing_paths 0

foreach timing_path [concat $setup_paths $hold_paths] {

    set slack [get_property SLACK $timing_path]

    if {$slack eq ""} {
        continue
    }

    incr valid_timing_paths

    puts "Timing slack: $slack ns"

    if {$slack < 0} {
        set timing_failed 1
    }
}

if {$valid_timing_paths == 0} {
    puts "No valid constrained timing paths found."
    puts "This is expected for a purely combinational design."
} elseif {$timing_failed} {
    error "Timing violation detected. Inspect $timing_report"
} else {
    puts "Timing analysis successful."
}

puts "============================================"



# ============================================================
# Build result
# ============================================================

set top [get_property top [get_filesets sources_1]]
set bitstream [file join $build_dir ${project_name}.runs impl_1 ${top}.bit]

if {![file exists $bitstream]} {
    error "Bitstream not found: $bitstream"
}

puts ""
puts "============================================"
puts " BUILD SUCCESSFUL"
puts "============================================"
puts "Bitstream: $bitstream"
puts "Timing report: $timing_report"
puts "============================================"
