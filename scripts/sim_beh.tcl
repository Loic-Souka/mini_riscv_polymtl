# Fichier     : sim_beh.tcl
# Description : Compilation et simulation comportementale de riscv_core
#               avec suivi du pipeline par étage et rapport détaillé
# --------------------------------------------------------
set work    "work"
set srcD    "../sources"
set top     "riscv_core"
set tb      "${top}_tb"
set wave    "${top}_wave"

# Order matters: package first, then leaf modules, then modules that depend on them
set modules [list \
    "riscv_pkg" \
    "half_adder" \
    "riscv_adder" \
    "eswp" \
    "dpm" \
    "riscv_alu" \
    "riscv_decoder" \
    "riscv_pc" \
    "riscv_rf" \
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

# --------------------------------------------------------
# Configuration des ondes (groupées par étage du pipeline)
# --------------------------------------------------------
if { ![batch_mode] } {
    if { [file exists "$wave.do"] } {
        do $wave.do
    } else {
        add wave -group "0. Global & Hazards" \
            /riscv_core_tb/clk \
            /riscv_core_tb/rstn \
            /riscv_core_tb/DUT/w_stall \
            /riscv_core_tb/DUT/w_transfert \
            -radix hex /riscv_core_tb/DUT/w_target

        add wave -group "1. IF" \
            -radix hex /riscv_core_tb/DUT/w_pc \
            /riscv_core_tb/DUT/o_imem_en \
            -radix hex /riscv_core_tb/imem_addr \
            -radix hex /riscv_core_tb/imem_read \
            -radix hex /riscv_core_tb/DUT/r_if_id.pc \
            /riscv_core_tb/DUT/r_if_id.flush

        add wave -group "2. ID" \
            -radix hex /riscv_core_tb/DUT/w_id_instr \
            -radix binary /riscv_core_tb/DUT/opcode \
            -radix unsigned /riscv_core_tb/DUT/rs1_addr \
            -radix unsigned /riscv_core_tb/DUT/rs2_addr \
            -radix unsigned /riscv_core_tb/DUT/rd_addr \
            -radix hex /riscv_core_tb/DUT/w_imm \
            /riscv_core_tb/DUT/w_uses_rs1 \
            /riscv_core_tb/DUT/w_uses_rs2 \
            -radix hex /riscv_core_tb/DUT/r_id_ex

        add wave -group "3. EX" \
            -radix hex /riscv_core_tb/DUT/r_id_ex.pc \
            -radix hex /riscv_core_tb/DUT/w_rs1_data \
            -radix hex /riscv_core_tb/DUT/w_rs2_data \
            -radix hex /riscv_core_tb/DUT/w_ex_rs1_fwd \
            -radix hex /riscv_core_tb/DUT/w_ex_rs2_fwd \
            -radix hex /riscv_core_tb/DUT/w_ex_i_src1 \
            -radix hex /riscv_core_tb/DUT/w_ex_alu_src2 \
            -radix hex /riscv_core_tb/DUT/w_ex_alu_res \
            -radix hex /riscv_core_tb/DUT/w_ex_eswp_res \
            /riscv_core_tb/DUT/w_zero \
            -radix hex /riscv_core_tb/DUT/r_ex_mem

        add wave -group "4. ME" \
            /riscv_core_tb/dmem_en \
            /riscv_core_tb/dmem_we \
            -radix hex /riscv_core_tb/dmem_addr \
            -radix hex /riscv_core_tb/dmem_write \
            -radix hex /riscv_core_tb/dmem_read \
            -radix hex /riscv_core_tb/DUT/r_mem_wb

        add wave -group "5. WB" \
            /riscv_core_tb/DUT/w_wb_wb \
            -radix unsigned /riscv_core_tb/DUT/w_wb_rd_addr \
            -radix hex /riscv_core_tb/DUT/w_wb_rd_data

        add wave -group "6. Register File" \
            -radix hex /riscv_core_tb/DUT/u_rf/regfile
    }
}

# --------------------------------------------------------
# Décodeur minimal RV32I + ESWP pour le log
# --------------------------------------------------------
proc decode_instr {hex_str} {
    if {![regexp {^[0-9a-fA-F]{8}$} $hex_str]} {
        return "UNDEF"
    }
    if {[string tolower $hex_str] eq "00000013"} {
        return "NOP"
    }
    scan $hex_str "%x" ins
    set op     [expr {$ins & 0x7F}]
    set rd     [expr {($ins >> 7)  & 0x1F}]
    set funct3 [expr {($ins >> 12) & 0x7}]
    set rs1    [expr {($ins >> 15) & 0x1F}]
    set rs2    [expr {($ins >> 20) & 0x1F}]
    set funct7 [expr {($ins >> 25) & 0x7F}]

    switch -- $op {
        55  { return [format "LUI  x%d" $rd] }
        111 { return [format "JAL  x%d" $rd] }
        103 { return [format "JALR x%d,x%d" $rd $rs1] }
        99  { return [format "BEQ  x%d,x%d" $rs1 $rs2] }
        3   { return [format "LW   x%d,(x%d)" $rd $rs1] }
        35  { return [format "SW   x%d,(x%d)" $rs2 $rs1] }
        85  {
            if {$funct3 >= 4} {
                return [format "ESWP x%d,imm" $rd]
            } else {
                return [format "ESWP x%d,x%d" $rd $rs1]
            }
        }
        19  {
            switch -- $funct3 {
                0 { return [format "ADDI x%d,x%d" $rd $rs1] }
                2 { return [format "SLTI x%d,x%d" $rd $rs1] }
                3 { return [format "SLTIU x%d,x%d" $rd $rs1] }
                4 { return [format "XORI x%d,x%d" $rd $rs1] }
                6 { return [format "ORI  x%d,x%d" $rd $rs1] }
                7 { return [format "ANDI x%d,x%d" $rd $rs1] }
                1 { return [format "SLLI x%d,x%d" $rd $rs1] }
                5 {
                    if {$funct7 == 32} {
                        return [format "SRAI x%d,x%d" $rd $rs1]
                    } else {
                        return [format "SRLI x%d,x%d" $rd $rs1]
                    }
                }
                default { return "IMM?" }
            }
        }
        51  {
            switch -- $funct3 {
                0 {
                    if {$funct7 == 32} {
                        return [format "SUB  x%d,x%d,x%d" $rd $rs1 $rs2]
                    } else {
                        return [format "ADD  x%d,x%d,x%d" $rd $rs1 $rs2]
                    }
                }
                1 { return [format "SLL  x%d,x%d,x%d" $rd $rs1 $rs2] }
                2 { return [format "SLT  x%d,x%d,x%d" $rd $rs1 $rs2] }
                3 { return [format "SLTU x%d,x%d,x%d" $rd $rs1 $rs2] }
                4 { return [format "XOR  x%d,x%d,x%d" $rd $rs1 $rs2] }
                5 {
                    if {$funct7 == 32} {
                        return [format "SRA  x%d,x%d,x%d" $rd $rs1 $rs2]
                    } else {
                        return [format "SRL  x%d,x%d,x%d" $rd $rs1 $rs2]
                    }
                }
                6 { return [format "OR   x%d,x%d,x%d" $rd $rs1 $rs2] }
                7 { return [format "AND  x%d,x%d,x%d" $rd $rs1 $rs2] }
                default { return "R-OP?" }
            }
        }
        default { return [format "OP:0x%02X" $op] }
    }
}

# --------------------------------------------------------
# Journalisation & compteurs de rapport
# --------------------------------------------------------
set test_name [expr {[info exists ::env(TEST)] ? $::env(TEST) : "riscv_basic"}]
transcript file "${test_name}_results.log"

set cnt_cycles     0
set cnt_stalls     0
set cnt_flushes    0
set cnt_rf_writes  0
set cnt_dmem_rd    0
set cnt_dmem_wr    0

echo "============================================================================================================================"
echo " Behavioral Simulation Log : $test_name"
echo "============================================================================================================================"
echo [format {%-4s | %-9s | %-8s | %-28s | %-22s | %-22s | %-18s | %s} \
    "CYC" "TIME" "IF (PC)" "ID (PC : INSTR)" "EX (PC : RES)" "ME (MEM / ALU)" "WB (RF WRITE)" "HAZARDS"]
echo "----------------------------------------------------------------------------------------------------------------------------"

# Suivi cycle par cycle sur front montant d'horloge après reset
when -label pipe_trace {/riscv_core_tb/clk == '1' && /riscv_core_tb/rstn == '1'} {
    incr ::cnt_cycles

    # --- IF ---
    set if_pc [examine -radix hex /riscv_core_tb/DUT/w_pc]

    # --- ID ---
    set id_pc    [examine -radix hex /riscv_core_tb/DUT/r_if_id.pc]
    set id_instr [examine -radix hex /riscv_core_tb/DUT/w_id_instr]
    set id_mnem  [decode_instr $id_instr]

    # --- EX ---
    set ex_pc   [examine -radix hex /riscv_core_tb/DUT/r_id_ex.pc]
    set ex_res  [examine -radix hex /riscv_core_tb/DUT/w_ex_mem_next.alu_res]
    set ex_xfer [examine /riscv_core_tb/DUT/w_transfert]
    set ex_tgt  [examine -radix hex /riscv_core_tb/DUT/w_target]
    if {$ex_xfer eq "1"} {
        set ex_str [format "%s -> T:%s" [string range $ex_pc 4 7] [string range $ex_tgt 4 7]]
    } else {
        set ex_str [format "%s : 0x%s" [string range $ex_pc 4 7] $ex_res]
    }

    # --- ME ---
    set me_en   [examine /riscv_core_tb/dmem_en]
    set me_we   [examine /riscv_core_tb/dmem_we]
    set me_addr [examine -radix hex /riscv_core_tb/dmem_addr]
    set me_wdat [examine -radix hex /riscv_core_tb/dmem_write]
    set me_alu  [examine -radix hex /riscv_core_tb/DUT/r_ex_mem.alu_res]
    if {$me_en eq "1" && $me_we eq "1"} {
        incr ::cnt_dmem_wr
        set me_str [format "SW \[0x%s\]<=%s" $me_addr $me_wdat]
    } elseif {$me_en eq "1"} {
        incr ::cnt_dmem_rd
        set me_str [format "LW \[0x%s\]" $me_addr]
    } else {
        set me_str [format "ALU:0x%s" $me_alu]
    }

    # --- WB ---
    set wb_en  [examine /riscv_core_tb/DUT/w_wb_wb]
    set wb_rd  [examine -radix unsigned /riscv_core_tb/DUT/w_wb_rd_addr]
    set wb_dat [examine -radix hex /riscv_core_tb/DUT/w_wb_rd_data]
    if {$wb_en eq "1" && [string is integer -strict $wb_rd] && $wb_rd != 0} {
        incr ::cnt_rf_writes
        set wb_str [format "x%-2d <= 0x%s" $wb_rd $wb_dat]
    } else {
        set wb_str "-"
    }

    # --- Hazards ---
    set stall [examine /riscv_core_tb/DUT/w_stall]
    set haz_list {}
    if {$stall eq "1"} {
        incr ::cnt_stalls
        lappend haz_list "STALL"
    }
    if {$ex_xfer eq "1"} {
        incr ::cnt_flushes
        lappend haz_list "FLUSH"
    }
    set haz_str [join $haz_list ","]

    echo [format {%-4d | %-9s | 0x%-6s | %s:%-14s (%s) | %-22s | %-22s | %-18s | %s} \
        $::cnt_cycles $now [string range $if_pc 4 7] \
        [string range $id_pc 4 7] $id_mnem $id_instr \
        $ex_str $me_str $wb_str $haz_str]
}

run 10 us

# --------------------------------------------------------
# Rapport de synthèse et état final du banc de registres
# --------------------------------------------------------
echo "============================================================================================================================"
echo " Simulation Summary ($test_name @ $now)"
echo "============================================================================================================================"
echo [format "  Total Active Cycles   : %d" $cnt_cycles]
echo [format "  Load-Use Stalls       : %d" $cnt_stalls]
echo [format "  Branch/Jump Flushes   : %d (2 cycles cancelled each)" $cnt_flushes]
echo [format "  Register File Writes  : %d (excluding x0)" $cnt_rf_writes]
echo [format "  DMEM Reads (LW)       : %d" $cnt_dmem_rd]
echo [format "  DMEM Writes (SW)      : %d" $cnt_dmem_wr]

echo "\n--- Final Register File State (at $now) ---"
for {set i 0} {$i < 32} {incr i} {
    if {![catch {examine -radix hex /riscv_core_tb/DUT/u_rf/regfile($i)} val_hex]} {
        set val_dec [examine -radix decimal /riscv_core_tb/DUT/u_rf/regfile($i)]
        echo [format {x%-2d = 0x%s (%s)} $i $val_hex $val_dec]
    } elseif {$i == 0} {
        echo [format {x%-2d = 0x00000000 (0)} $i]
    }
}

# Flush and restore default QuestaSim transcript
transcript file transcript

if { ![batch_mode] } {
    wave zoom full
}