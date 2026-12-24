# Fichier     : sim_alu.tcl
# Description : Compilation et simulation comportementale de riscv_alu
# --------------------------------------------------------
set work    "work"
set srcD    "../sources"
set top     "riscv_alu"
set tb      "${top}_tb"
set wave    "${top}_wave"

# Order matters: package first, then leaf modules, then modules that depend on them
set modules [list \
    "riscv_pkg" \
    "half_adder" \
    "riscv_adder" \
    "eswp" \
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
        add wave -binary   /riscv_alu_tb/i_opcode
        add wave           /riscv_alu_tb/i_arith
        add wave           /riscv_alu_tb/i_sign
        add wave -unsigned /riscv_alu_tb/i_shamt
        add wave -hex      /riscv_alu_tb/i_src1
        add wave -hex      /riscv_alu_tb/i_src2
        add wave -hex      /riscv_alu_tb/o_res
    }
}

# Exécution jusqu'à l'assertion de fin du testbench
transcript file alu_results.log
onbreak {resume}
run -all
transcript file ""

if { ![batch_mode] } {
    wave zoom full
}