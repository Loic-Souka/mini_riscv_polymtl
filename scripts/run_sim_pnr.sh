#!/bin/bash
set -e

export TEST=${1:-riscv_basic}

# Ensure the pnr output folder exists for work library, logs, and VCD
mkdir -p ../simulation/pnr

cp "../asm/${TEST}.mem" ../simulation/riscv_basic.mem

cd ../simulation
vsim -gui -do ../scripts/sim_pnr.tcl &