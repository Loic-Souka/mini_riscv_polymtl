#!/bin/bash
set -e

mkdir -p ../simulation
cd ../simulation
vsim -gui -do ../scripts/sim_alu.tcl &