#!/bin/bash
set -e

export TEST=${1:-riscv_basic}

# Skip make since riscv_basic.mem and riscv_fibo.mem are already pre-compiled
# make -C ../asm riscv BENCHMARK=${TEST}.S

# Ensure the syn output folder exists for work library and VCD
mkdir -p ../simulation/syn

cp "../asm/${TEST}.mem" ../simulation/riscv_basic.mem

cd ../simulation
vsim -gui -do ../scripts/sim_syn.tcl &