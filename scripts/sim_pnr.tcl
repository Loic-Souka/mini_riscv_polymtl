# ==============================================================================
# Fichier     : sim_pnr.tcl
# Description : Compilation et simulation temporelle post-PnR (riscv_core)
# ==============================================================================

set work "pnr/work"
set srcD $::env(SRC_DIR)
set top  "riscv_core"
set tb   "${top}_tb"

# Netlist et SDF exportés depuis Innovus
set net  "$::env(PNR_NET_DIR)/${top}.pnr"
set vcd  "pnr/${top}.pnr.vcd"
set wave "${top}_wave"
set dut  "dut"

# Copie du fichier modelsim.ini et association de la librairie des cellules standards
vmap -c
vmap gsclib045 /CMC/kits/cadence/GPDK045/simlib/gsclib045_slow

# Mise à jour de la librairie de travail
file mkdir pnr
if { [file exists $work] } {
    vdel -all -lib $work
}
vlib $work
vmap work $work

# Compilation : package, mémoire DPM, netlist Verilog post-PnR, et banc d'essai
vcom -2008 -work work $srcD/riscv_pkg.vhd
vcom -2008 -work work $srcD/dpm.vhd
vlog -work work ${net}.v
vcom -2008 -work work $srcD/${tb}.vhd

# Simulation temporelle avec annotation SDF post-PnR (délais max, +notimingchecks pour éviter les faux X aux bornes)
vsim -L gsclib045 -t ps -sdfmax ${dut}=${net}.sdf work.${tb}

# Enregistrement de l'activité au format VCD
vcd file $vcd
vcd add /${tb}/${dut}/*

# Configuration des ondes (mode GUI uniquement)
if { ![batch_mode] } {
    # Étape 1 : Signaux principaux du banc d'essai
    add wave -divider "Top-Level Testbench"
    add wave -radix hex /${tb}/*

    # Étape 2 : Banc de registres (x1 à x31)
    add wave -divider "Register File"
    for {set i 1} {$i <= 31} {incr i} {
        catch { add wave -radix hex -label "x${i}" "/${tb}/${dut}/\\u_rf_regfile\[${i}\] " }
    }
}

# Fichier log nommé selon le benchmark (défaut : riscv_basic)
set test_name [expr {[info exists ::env(TEST)] ? $::env(TEST) : "riscv_basic"}]
set log_file  "pnr/${test_name}_pnr_results.log"
transcript file $log_file

echo "========================================================"
echo " Post-PnR Simulation Log : $test_name"
echo " Netlist : ${net}.v"
echo " SDF     : ${net}.sdf"
echo "========================================================"

# Mémorisation de l'état précédent des registres pour détecter chaque écriture
array set rf_prev {}
for {set i 1} {$i <= 31} {incr i} {
    set rf_prev($i) "00000000"
}

# Suivi des registres sur le front descendant (après stabilisation des délais SDF)
when -label rf_log "/${tb}/clk == '0' && /${tb}/rstn == '1'" {
    for {set i 1} {$i <= 31} {incr i} {
        set sig "/${tb}/${dut}/\\u_rf_regfile\[${i}\] "
        if {![catch {examine -radix hex $sig} val]} {
            if {$val ne $rf_prev($i)} {
                set rf_prev($i) $val
                echo [format {%12s | RF   : x%-2d <= 0x%s} $now $i $val]
            }
        }
    }
}

# Suivi des écritures en mémoire de données (SW) sur le front montant (comme MEM0)
when -label dmem_log "/${tb}/clk == '1' && /${tb}/rstn == '1' && /${tb}/dmem_en == '1' && /${tb}/dmem_we == '1'" {
    set addr [examine -radix hex /${tb}/dmem_addr]
    set val  [examine -radix hex /${tb}/dmem_write]
    echo [format {%12s | DMEM : [0x%s] <= 0x%s} $now $addr $val]
}

# Durée fixe (100 cycles à PERIOD = 100 ns) car le testbench n'a pas de stop
run 10000 ns
vcd flush

# État final du banc de registres (x0 à x31)
echo "\n--- Final Register File State (at $now) ---"
echo [format {x%-2d = 0x00000000 (0)} 0]
for {set i 1} {$i <= 31} {incr i} {
    set sig "/${tb}/${dut}/\\u_rf_regfile\[${i}\] "
    if {![catch {examine -radix hex $sig} val_hex]} {
        if {[string is xdigit -strict $val_hex]} {
            set val_dec [examine -radix decimal $sig]
            echo [format {x%-2d = 0x%s (%s)} $i $val_hex $val_dec]
        } else {
            echo [format {x%-2d = 0x%s (contains X/U/Z)} $i $val_hex]
        }
    } else {
        echo [format {x%-2d = <signal not found>} $i]
    }
}

# Fermeture du log et retour au transcript par défaut
transcript file transcript

if { ![batch_mode] } {
    wave zoom full
}