# File        : init.tcl
# Description : Innovus initialization for riscv_core
# ---------------------------------------------------

set DESIGN riscv_core

# LEF libraries (technology + standard cell macros)
set init_lef_file [list \
    $::env(BE_LEF_LIB)/gsclib045_tech.lef \
    $::env(BE_LEF_LIB)/gsclib045_macro.lef \
]

# Post-synthesis netlist and top-level module
set init_verilog $::env(SYN_NET_DIR)/${DESIGN}.syn.v
set init_design_settop 1
set init_top_cell $DESIGN

# Power and ground nets
set init_gnd_net VSS
set init_pwr_net VDD

# MMMC configuration file
set init_mmmc_file $::env(CONST_DIR)/mmmc.tcl

# Load design
init_design