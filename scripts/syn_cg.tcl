# ==============================================================================
# Fichier     : syn_cg.tcl
# Description : Synthèse logique de riscv_core avec Clock Gating (Genus)
# ==============================================================================

set DESIGN "riscv_core"

# 1. Configuration générale
set_db information_level 9
set_db hdl_vhdl_read_version 2008
set_db init_hdl_search_path $::env(SRC_DIR)

# Activer le clock gating AVANT l'élaboration
set_db lp_insert_clock_gating true

# 2. Chargement des librairies GPDK045
set_db init_lib_search_path [list $::env(FE_TIM_LIB) $::env(BE_QRC_LIB) $::env(BE_LEF_LIB)]
read_libs -max_libs slow_vdd1v0_basicCells.lib -min_libs fast_vdd1v0_basicCells.lib
read_physical -lef [list gsclib045_tech.lef gsclib045_macro.lef]
read_qrc gpdk045.tch
set_db interconnect_mode ple

# 3. Lecture des fichiers VHDL (dans l'ordre des dépendances) et élaboration
read_hdl -vhdl [list \
    riscv_pkg.vhd \
    half_adder.vhd \
    riscv_adder.vhd \
    riscv_alu.vhd \
    riscv_pc.vhd \
    riscv_rf.vhd \
    riscv_decoder.vhd \
    eswp.vhd \
    riscv_core.vhd \
]

elaborate $DESIGN
check_design -unresolved $DESIGN

# 4. Contraintes temporelles
read_sdc $::env(CONST_DIR)/timing.sdc
report_timing -lint > $::env(SYN_CG_REP_DIR)/${DESIGN}.timing_lint.rpt
report_clocks > $::env(SYN_CG_REP_DIR)/${DESIGN}.clk.rpt
report_clocks -generated >> $::env(SYN_CG_REP_DIR)/${DESIGN}.clk.rpt

# 5. Synthèse (générique, mapping, optimisation)
set_db syn_generic_effort high
syn_generic $DESIGN
write_hdl > $::env(SYN_CG_NET_DIR)/${DESIGN}.syn_gen.v

set_db syn_map_effort high
syn_map $DESIGN
write_hdl > $::env(SYN_CG_NET_DIR)/${DESIGN}.syn_map.v

set_db syn_opt_effort high
syn_opt $DESIGN
write_hdl > $::env(SYN_CG_NET_DIR)/${DESIGN}.syn_opt.v

# 6. Exportation de la netlist finale, SDF et SDC
write_hdl > $::env(SYN_CG_NET_DIR)/${DESIGN}.syn.v
write_sdf -nonegchecks -setuphold split -version 2.1 > $::env(SYN_CG_NET_DIR)/${DESIGN}.syn.sdf
write_sdc > $::env(CONST_DIR)/${DESIGN}.syn_cg.sdc

# 7. Rapports post-synthèse (incluant le rapport de clock gating)
report_timing > $::env(SYN_CG_REP_DIR)/${DESIGN}.syn.timing.rpt
report_area   > $::env(SYN_CG_REP_DIR)/${DESIGN}.syn.area.rpt
report_gates  > $::env(SYN_CG_REP_DIR)/${DESIGN}.syn.gates.rpt
report_power  > $::env(SYN_CG_REP_DIR)/${DESIGN}.syn.power.rpt
report_clock_gating > $::env(SYN_CG_REP_DIR)/${DESIGN}.syn.cg.rpt

exit