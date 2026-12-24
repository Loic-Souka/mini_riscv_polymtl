# Fichier     : sim_pc.tcl
# Description : Compilation et simulation comportementale de riscv_pc
# --------------------------------------------------------
set work    "work"
set srcD    "../sources"
set top     "riscv_pc"
set tb      "${top}_tb"
set wave    "${top}_wave"


set modules [list \
    "riscv_pkg" \
    "half_adder" \
    "riscv_adder" \
]

# Copie du fichier modelsim.ini
vmap -c

# Mise à jour de la librairie de travail
if { [file exists $work] } {
    vdel -all -lib $work
}
vlib $work
vmap work $work

# Compilation
foreach module $modules {
    vcom -2008 -work work $srcD/$module.vhd
}
vcom -2008 -work work $srcD/$top.vhd
vcom -2008 -work work $srcD/$tb.vhd

# Simulation
vsim -voptargs=+acc work.$tb

# Configuration des ondes
if { ![batch_mode] } {
    if { [file exists "$wave.do"] } {
        do $wave.do
    } else {
        add wave      /riscv_pc_tb/i_clk
        add wave      /riscv_pc_tb/i_rstn
        add wave      /riscv_pc_tb/i_stall
        add wave      /riscv_pc_tb/i_transfert
        add wave -hex /riscv_pc_tb/target
        add wave -hex /riscv_pc_tb/o_pc
    }
}


when -label pc_log {/riscv_pc_tb/i_clk == '0'} {
    set rstn  [examine /riscv_pc_tb/i_rstn]
    set stall [examine /riscv_pc_tb/i_stall]
    set tr    [examine /riscv_pc_tb/i_transfert]
    set tgt   [examine -radix hex /riscv_pc_tb/target]
    set pc    [examine -radix hex /riscv_pc_tb/o_pc]
    echo [format "%8s | rstn=%s stall=%s transfert=%s target=0x%s | o_pc=0x%s" $now $rstn $stall $tr $tgt $pc]
}

# Exécution jusqu'à l'assertion de fin du testbench
transcript file pc_results.log
onbreak {resume}
run -all
transcript file ""

if { ![batch_mode] } {
    wave zoom full
}