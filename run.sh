#!/bin/bash
# Usage: ./run.sh [test_name] [seed] [log_file]
# Compiles DUT + UVM TB and runs in batch mode with Questa (UVM 1.2 bundled).
Q=/mnt/c/altera_standard/25.1std/questa_fse/win64
TEST=${1:-adder_base_test}
SEED=${2:-1}
LOG_FILE=${3:-adder.log}
cd "$(dirname "$0")" || exit 1
[ -d work ] && [ ! -f work/_info ] && rm -rf work
$Q/vlib.exe work >/dev/null
$Q/vlog.exe -sv -work work -timescale 1ns/1ps +acc \
  +incdir+tb/common/logger+tb/common/packet+tb/common/env \
  +incdir+tb/adder/agent+tb/adder/sequences+tb/adder/env+tb/adder/tests \
  +incdir+tb/packet/agent+tb/packet/sequences+tb/packet/env+tb/packet/tests \
  dut/adder.sv dut/packet_capture.sv tb/adder/adder_if.sv \
  tb/packet/packet_if.sv tb/tb_pkg.sv tb/top.sv || exit 1
$Q/vsim.exe -c -sv_seed $SEED work.top +UVM_TESTNAME=$TEST +LOG_FILE=$LOG_FILE \
  -do "run -all; quit -f"
