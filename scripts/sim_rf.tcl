# Fichier     : sim_rf.tcl
# Description : Compilation et simulation comportementale de riscv_rf
# --------------------------------------------------------
set work    "work"
set srcD    "../sources"
set top     "riscv_rf"
set tb      "${top}_tb"
set wave    "${top}_wave"

# Order matters: package first
set modules [list \
    "riscv_pkg" \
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
        add wave           /riscv_rf_tb/i_clk
        add wave           /riscv_rf_tb/i_rstn
        add wave           /riscv_rf_tb/i_we
        add wave -unsigned /riscv_rf_tb/i_addr_w
        add wave -hex      /riscv_rf_tb/i_data_w
        add wave -unsigned /riscv_rf_tb/i_addr_ra
        add wave -hex      /riscv_rf_tb/o_data_ra
        add wave -unsigned /riscv_rf_tb/i_addr_rb
        add wave -hex      /riscv_rf_tb/o_data_rb
        add wave -hex      /riscv_rf_tb/uut/regfile
    }
}

# Transcription des registres
when -label rf_log {/riscv_rf_tb/i_clk == '1' && /riscv_rf_tb/i_we == '1' && /riscv_rf_tb/i_rstn == '1'} {
    set rd  [examine -radix unsigned /riscv_rf_tb/i_addr_w]
    set val [examine -radix hex /riscv_rf_tb/i_data_w]
    if { $rd != 0 } {
        echo [format "%8s | x%-2d <= 0x%s" $now $rd $val]
    }
}

# Exécution jusqu'à l'assertion de fin du testbench
transcript file _rerfsults.log
onbreak {resume}
run -all
transcript file ""

if { ![batch_mode] } {
    wave zoom full
}