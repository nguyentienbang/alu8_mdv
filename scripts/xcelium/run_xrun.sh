#!/usr/bin/env bash
# ============================================================================
# File    : scripts/xcelium/run_xrun.sh
# Mô tả   : Chạy 1 test MDV trên Cadence Xcelium, thu độ phủ vào cov_work/.
# Dùng    : bash scripts/xcelium/run_xrun.sh [TEST] [SEED] [N]
#   -coverage all   : bật mọi loại độ phủ (block, expr, fsm, toggle, functional, assertion)
#   -covdut alu8    : chỉ đo độ phủ CODE của module alu8 (không đo testbench)
#   -covtest <tên>  : tên lần chạy -> cov_work/scope/<tên>
# ============================================================================
set -e
TEST=${1:-random}; SEED=${2:-1}; N=${3:-1000}
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
OUT=$ROOT/build/xcelium
mkdir -p "$OUT/logs"
cd "$ROOT"                      # file .f dùng đường dẫn tính từ thư mục gốc

xrun -sv -timescale 1ns/1ps -access +rwc \
     -f scripts/filelists/rtl.f -f scripts/filelists/tb_mdv.f \
     -top tb_alu8_mdv -xmlibdirname "$OUT/xcelium.d" \
     -coverage all -covdut alu8 -covoverwrite \
     -covworkdir "$OUT/cov_work" -covscope scope -covtest "${TEST}_s${SEED}" \
     -svseed "$SEED" +TEST="$TEST" +N="$N" \
     -l "$OUT/logs/${TEST}_s${SEED}.log"
