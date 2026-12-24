#!/bin/bash
set -e

export TEST=${1:-riscv_basic}

cp "../asm/${TEST}.mem" ../simulation/riscv_basic.mem

cd ../simulation
vsim -gui -do ../scripts/sim_beh.tcl &