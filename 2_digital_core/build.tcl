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

set project_file [file join $build_dir ${project_name}.xpr]
if {[file exists $project_file]} {
    open_project $project_file
    if {[get_property PART [current_project]] ne $project_part} {
        error "Existing project targets [get_property PART [current_project]], expected $project_part"
    }
} else {
    create_project $project_name $build_dir -part $project_part
}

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

set existing_sources {}
foreach source [get_files -quiet -of_objects [get_filesets sources_1]] {
    lappend existing_sources [file normalize [get_property NAME $source]]
}

foreach source_file $vhdl_files {
    if {[lsearch -exact $existing_sources [file normalize $source_file]] < 0} {
        add_files -fileset sources_1 -norecurse $source_file
    }
}

foreach source $existing_sources {
    if {[string first "${source_dir}/" $source] == 0 && [lsearch -exact $vhdl_files $source] < 0} {
        remove_files -fileset sources_1 [get_files $source]
    }
}


# ============================================================
# Add constraints
# ============================================================

set constraints_file [file join $constraints_dir zybo.xdc]

if {![file exists $constraints_file]} {
    error "Constraints file not found: $constraints_file"
}

set existing_constraints {}
foreach constraint [get_files -quiet -of_objects [get_filesets constrs_1]] {
    lappend existing_constraints [file normalize [get_property NAME $constraint]]
}
if {[lsearch -exact $existing_constraints [file normalize $constraints_file]] < 0} {
    add_files -fileset constrs_1 -norecurse $constraints_file
}


# ============================================================
# Configure project
# ============================================================

set_property top high_castle_top [get_filesets sources_1]

update_compile_order -fileset sources_1
puts "Selected top: [get_property top [get_filesets sources_1]]"


# ============================================================
# Synthesis, implementation and bitstream generation
# ============================================================

proc report_port_constraint_issues {run_names start_time} {
    set unmatched {}
    set missing {}
    set placement {}

    foreach run_name $run_names {
        set run_log [file join [get_property DIRECTORY [get_runs $run_name]] runme.log]
        if {![file exists $run_log] || [file mtime $run_log] < $start_time} {
            continue
        }

        set log_handle [open $run_log r]
        set log_text [read $log_handle]
        close $log_handle

        foreach line [split $log_text "\n"] {
            if {[regexp {\[Vivado 12-584\] No ports matched} $line]} {
                lappend unmatched $line
            } elseif {[regexp {\[DRC (UCIO-1|NSTD-1)\]} $line]} {
                lappend missing $line
            } elseif {[regexp {\[Place 30-58\]} $line]} {
                lappend placement $line
            } elseif {[llength $placement] > 0 && [regexp {^[[:space:]]*Term:} $line]} {
                lappend placement [string trim $line]
            }
        }
    }

    if {[llength $unmatched] > 0} {
        puts stderr "CONSTRAINT PORT MISMATCH: XDC references ports not found in the design:"
        foreach line [lsort -unique $unmatched] { puts stderr $line }
    }
    if {[llength $missing] > 0} {
        puts stderr "CONSTRAINT PORT MISMATCH: Design ports are missing pin locations or I/O standards:"
        foreach line [lsort -unique $missing] { puts stderr $line }
    }
    if {[llength $placement] > 0} {
        puts stderr "IO PLACEMENT FAILURE: Check the ports below for missing or incompatible pin and I/O-standard constraints:"
        foreach line [lsort -unique $placement] { puts stderr $line }
    }
}

set build_start_time [clock seconds]
set synth_run [get_runs synth_1]
set impl_run [get_runs impl_1]
set expected_bitstream [file join $build_dir ${project_name}.runs impl_1 [get_property top [get_filesets sources_1]].bit]

if {[get_property NEEDS_REFRESH $synth_run] ||
    ([get_property STATUS $synth_run] ne "synth_design Complete!" && [get_property STATUS $synth_run] ne "Not started")} {
    reset_run synth_1
}

if {[get_property NEEDS_REFRESH $impl_run] ||
    ([get_property STATUS $impl_run] ne "write_bitstream Complete!" && [get_property STATUS $impl_run] ne "Not started") ||
    ([get_property STATUS $impl_run] eq "write_bitstream Complete!" && ![file exists $expected_bitstream])} {
    reset_run impl_1
}

if {[get_property STATUS $impl_run] eq "write_bitstream Complete!" && [file exists $expected_bitstream]} {
    puts "Implementation and bitstream are up to date."
} else {
    launch_runs impl_1 -to_step write_bitstream
    if {[catch {wait_on_run impl_1} run_error run_options]} {
        report_port_constraint_issues {synth_1 impl_1} $build_start_time
        return -options $run_options $run_error
    }
    report_port_constraint_issues {synth_1 impl_1} $build_start_time
}

if {[get_property STATUS $impl_run] ne "write_bitstream Complete!"} {
    error "Bitstream generation failed. Inspect synthesis and implementation logs."
}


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
