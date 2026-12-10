#!/usr/bin/env bash
# ============================================================================
# File    : scripts/questa/run_uvm_questa.sh
# Mô tả   : BƯỚC 11 - Chạy testbench UVM trên Questa.
# Dùng    : bash scripts/questa/run_uvm_questa.sh [alu8_random_test|alu8_corner_test] [SEED] [N]
# Lưu ý   : Questa có sẵn thư viện UVM biên dịch sẵn (uvm-1.2 / UVM 2017/2020).
#           Chỉ cần chỉ đường dẫn tới thư mục chứa uvm_macros.svh qua UVM_SRC.
#           Đường dẫn mặc định dưới đây có thể khác trên máy bạn - hãy sửa lại.
# ============================================================================
set -e
TESTNAME=${1:-alu8_random_test}; SEED=${2:-1}; N=${3:-1000}
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
UVM_SRC=${UVM_SRC:-$(dirname "$(which vsim)")/../verilog_src/uvm-1.2/src}
OUT=$ROOT/build/questa_uvm
mkdir -p "$OUT/logs" "$OUT/cov"
cd "$ROOT"
[ -d "$OUT/work" ] || vlib "$OUT/work"

vlog -sv -work "$OUT/work" +cover=bcesft -f scripts/filelists/rtl.f
vlog -sv -work "$OUT/work" +incdir+"$UVM_SRC" -f scripts/filelists/tb_uvm.f

vsim -c -lib "$OUT/work" tb_top_uvm -coverage -sv_seed "$SEED" \
     +UVM_TESTNAME="$TESTNAME" +N="$N" +UVM_VERBOSITY=UVM_LOW \
     -l "$OUT/logs/${TESTNAME}_s${SEED}.log" \
     -do "coverage save -onexit $OUT/cov/${TESTNAME}_s${SEED}.ucdb; run -all; quit -f"
