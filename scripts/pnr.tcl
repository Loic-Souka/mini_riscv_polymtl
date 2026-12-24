# File        : pnr.tcl
# Description : Init, Floorplan, Power, Pin Placement, Placement, CTS,
#               Route, Opt & Verification for riscv_core
# --------------------------------------------------------------------------

set DESIGN riscv_core
setMultiCpuUsage -localCpu 8

set init_lef_file [list $::env(BE_LEF_LIB)/gsclib045_tech.lef $::env(BE_LEF_LIB)/gsclib045_macro.lef]
set init_verilog $::env(SYN_NET_DIR)/riscv_core.syn.v
set init_design_settop 1
set init_top_cell riscv_core
set init_gnd_net VSS
set init_pwr_net VDD
set init_mmmc_file $::env(CONST_DIR)/mmmc.tcl

# ==========================================================================
# 0. DESIGN INITIALIZATION
# ==========================================================================
# Assumes init_lef_file, init_verilog, init_top_cell, init_pwr_net,
# init_gnd_net, and init_mmmc_file are already set in the Innovus session.
init_design

# ==========================================================================
# 1. FLOORPLANNING
# ==========================================================================
# Ratio H/W = 0.9, Core Utilization = 0.6 (60%), Core-to-Die margins = 5 um
floorPlan -site CoreSite -r 0.9 0.6 5 5 5 5

# ==========================================================================
# 2. POWER PLANNING
# ==========================================================================
# Logical power/ground and tie-cell connections
globalNetConnect VDD -type pgpin -pin VDD -inst * -override
globalNetConnect VSS -type pgpin -pin VSS -inst * -override
globalNetConnect VDD -type tiehi -inst * -override
globalNetConnect VSS -type tielo -inst * -override

# Core power ring (Metal5 horizontal, Metal6 vertical)
addRing -nets {VDD VSS} -type core_rings \
    -layer {top Metal5 bottom Metal5 left Metal6 right Metal6} \
    -width 1.0 -spacing 0.5 -offset 1.0

# Distribute power rails horizontally across standard cell rows
sroute -nets { VDD VSS } -connect { corePin padPin } -allowJogging 1

# ==========================================================================
# 3. I/O PIN PLACEMENT
# ==========================================================================
# Spread all riscv_core I/O ports evenly across the four die edges
set all_pins [lsort [dbGet top.terms.name]]
set n [llength $all_pins]
set q1 [expr {$n / 4}]
set q2 [expr {$n / 2}]
set q3 [expr {(3 * $n) / 4}]

setPinAssignMode -pinEditInBatch true

# Edge 0 (Left) - Metal3
editPin -pin [lrange $all_pins 0 [expr {$q1 - 1}]] -edge 0 -layer 3 -spreadType SIDE \
    -offsetStart 2 -offsetEnd 2 -spreadDirection clockwise \
    -pinWidth 0.08 -pinDepth 0.335 -fixOverlap 1

# Edge 1 (Top) - Metal4
editPin -pin [lrange $all_pins $q1 [expr {$q2 - 1}]] -edge 1 -layer 4 -spreadType SIDE \
    -offsetStart 2 -offsetEnd 2 -spreadDirection clockwise \
    -pinWidth 0.08 -pinDepth 0.335 -fixOverlap 1

# Edge 2 (Right) - Metal3
editPin -pin [lrange $all_pins $q2 [expr {$q3 - 1}]] -edge 2 -layer 3 -spreadType SIDE \
    -offsetStart 2 -offsetEnd 2 -spreadDirection clockwise \
    -pinWidth 0.08 -pinDepth 0.335 -fixOverlap 1

# Edge 3 (Bottom) - Metal4
editPin -pin [lrange $all_pins $q3 end] -edge 3 -layer 4 -spreadType SIDE \
    -offsetStart 2 -offsetEnd 2 -spreadDirection counterclockwise \
    -pinWidth 0.08 -pinDepth 0.335 -fixOverlap 1

setPinAssignMode -pinEditInBatch false
checkPinAssignment

# ==========================================================================
# 4. PLACEMENT
# ==========================================================================
timeDesign -prePlace -outDir $::env(PNR_REP_DIR)/timing

setDesignMode -process 45 -flowEffort standard
setPlaceMode -timingDriven true \
    -place_global_cong_effort auto \
    -place_global_reorder_scan false

# --- Alternative: Uncomment below if using DFT ---
# setPlaceMode -place_global_reorder_scan true
# defIn $::env(SYN_NET_DIR)/${DESIGN}.syn.scandef
# setScanReorderMode -compLogic true

place_opt_design

# Uncomment if using DFT to export reordered scan chain:
# defOutBySection $::env(PNR_NET_DIR)/${DESIGN}.place.scandef -noNets -noComps -scanChains

# ==========================================================================
# 5. CLOCK TREE SYNTHESIS (CTS) & POST-CTS OPTIMIZATION
# ==========================================================================
set_ccopt_property buffer_cells [list \
    CLKBUFX20 CLKBUFX16 CLKBUFX12 CLKBUFX8 CLKBUFX6 CLKBUFX4 CLKBUFX3 CLKBUFX2 \
]
set_ccopt_property inverter_cells [list \
    CLKINVX20 CLKINVX16 CLKINVX12 CLKINVX8 CLKINVX6 CLKINVX4 CLKINVX3 CLKINVX2 CLKINVX1 \
]
set_ccopt_property use_inverters true
set_ccopt_property clock_gating_cells TLATNTSCA*

clock_opt_design
optDesign -postCTS -hold

# Post-CTS setup and hold timing checks
timeDesign -postCTS -outDir $::env(PNR_REP_DIR)/timing
timeDesign -postCTS -hold -outDir $::env(PNR_REP_DIR)/timing

# ==========================================================================
# 6. ROUTING & POST-ROUTE OPTIMIZATION
# ==========================================================================
routeDesign
optDesign -postRoute
optDesign -postRoute -hold

# Post-route setup and hold timing checks
timeDesign -postRoute -outDir $::env(PNR_REP_DIR)/timing
timeDesign -postRoute -hold -outDir $::env(PNR_REP_DIR)/timing
saveDesign $::env(PNR_NET_DIR)/${DESIGN}.enc
# ==========================================================================
# 7. VERIFICATION
# ==========================================================================
verifyConnectivity -type all -error 1000 -warning 50
verify_drc