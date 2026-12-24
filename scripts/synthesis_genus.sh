# ==============================================================================
# Fichier     : syn.tcl
# Description : Script complet de synthèse logique sous Cadence Genus (GPDK045)
# ==============================================================================

set DESIGN  "riscv_core"
set USE_CG  true ;# Mettre à false pour la synthèse de base (sans clock gating)

# Répertoires de sortie selon le mode choisi
if { $USE_CG } {
    set NET_DIR $::env(SYN_CG_NET_DIR)
    set REP_DIR $::env(SYN_CG_REP_DIR)
} else {
    set NET_DIR $::env(SYN_NET_DIR)
    set REP_DIR $::env(SYN_REP_DIR)
}

file mkdir $NET_DIR
file mkdir $REP_DIR

# ------------------------------------------------------------------------------
# 0. Configuration générale et bibliothèques (GPDK045, 45 nm)
# ------------------------------------------------------------------------------
set_db max_cpus_per_server 8
set_db information_level   6
set_db hdl_vhdl_read_version 2008
set_db interconnect_mode   global

set LIB_PATH "/CMC/kits/cadence/GPDK045/gsclib045_all_v4.8/gsclib045"
set_db init_lib_search_path [list "${LIB_PATH}/timing" "${LIB_PATH}/lef"]
set_db library     { slow_vdd1v0_basicCells.lib }
set_db lef_library { gsclib045_tech.lef gsclib045_macro.lef }

# Activation du Clock Gating (doit être défini AVANT elaborate)
set_db lp_insert_clock_gating $USE_CG

# ------------------------------------------------------------------------------
# 1. Lecture des sources VHDL et élaboration
# ------------------------------------------------------------------------------
set SRC_DIR $::env(SRC_DIR)

# Adapter la liste selon les noms exacts de vos fichiers VHDL
set VHDL_FILES [list \
    "${SRC_DIR}/riscv_pkg.vhd" \
    "${SRC_DIR}/riscv_adder.vhd" \
    "${SRC_DIR}/riscv_alu.vhd" \
    "${SRC_DIR}/riscv_pc.vhd" \
    "${SRC_DIR}/riscv_rf.vhd" \
    "${SRC_DIR}/riscv_decoder.vhd" \
    "${SRC_DIR}/riscv_eswp.vhd" \
    "${SRC_DIR}/riscv_core.vhd" \
]

foreach f $VHDL_FILES {
    read_hdl -vhdl $f
}

elaborate $DESIGN
check_design -unresolved > ${REP_DIR}/${DESIGN}.check_design.rpt

# ------------------------------------------------------------------------------
# 2. Application et vérification des contraintes
# ------------------------------------------------------------------------------
read_sdc $::env(CONST_DIR)/timing.sdc

report_timing -lint        >  ${REP_DIR}/${DESIGN}.timing_lint.rpt
report_clocks              >  ${REP_DIR}/${DESIGN}.clk.rpt
report_clocks -generated   >> ${REP_DIR}/${DESIGN}.clk.rpt

# ------------------------------------------------------------------------------
# 3. Synthèse (Générique -> Mapping -> Optimisation)
# ------------------------------------------------------------------------------
set_db syn_generic_effort high
syn_generic $DESIGN
write_hdl > ${NET_DIR}/${DESIGN}.syn_gen.v

set_db syn_map_effort high
syn_map $DESIGN
write_hdl > ${NET_DIR}/${DESIGN}.syn_map.v

set_db syn_opt_effort high
syn_opt $DESIGN
write_hdl > ${NET_DIR}/${DESIGN}.syn_opt.v

# ------------------------------------------------------------------------------
# 4. Exportation de la Netlist, du SDF et du SDC
# ------------------------------------------------------------------------------
write_hdl > ${NET_DIR}/${DESIGN}.syn.v
write_sdf -nonegchecks -setuphold split -version 2.1 > ${NET_DIR}/${DESIGN}.syn.sdf
write_sdc > $::env(CONST_DIR)/${DESIGN}.syn.sdc

# ------------------------------------------------------------------------------
# 5. Rapports post-synthèse
# ------------------------------------------------------------------------------
report_timing       > ${REP_DIR}/${DESIGN}.syn.timing.rpt
report_area         > ${REP_DIR}/${DESIGN}.syn.area.rpt
report_gates        > ${REP_DIR}/${DESIGN}.syn.gates.rpt
report_power        > ${REP_DIR}/${DESIGN}.syn.power.rpt
report_clock_gating > ${REP_DIR}/${DESIGN}.syn.cg.rpt