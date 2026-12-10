#!/usr/bin/env bash
# ============================================================================
# File    : scripts/verilator/run_verilator_cov.sh
# Mô tả   : Chạy testbench directed bằng Verilator và đo ĐỘ PHỦ CODE
#           (line + toggle). Kết quả: build/verilator/coverage.dat và thư mục
#           build/verilator/annotated/ chứa mã nguồn được chú thích số lần chạy.
# Dùng    : bash scripts/verilator/run_verilator_cov.sh [tb_top] [file_tb]
# ============================================================================
set -e
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
TOP=${1:-tb_alu8_directed}
TBFILE=${2:-$ROOT/tb/01_directed/tb_alu8_directed.sv}
OUT=$ROOT/build/verilator
rm -rf "$OUT" && mkdir -p "$OUT" && cd "$OUT"

verilator --cc --exe --build -j 0 --timing \
  --coverage-line --coverage-toggle \
  -Wno-fatal -Wno-lint -Wno-style \
  --top-module "$TOP" --prefix Vtop -Mdir obj \
  "$ROOT/rtl/alu8_defs_pkg.sv" "$ROOT/rtl/alu8.sv" \
  "$TBFILE" "$ROOT/scripts/verilator/sim_main.cpp" > build.log

./obj/Vtop                                   # chạy mô phỏng -> coverage.dat

# Tạo báo cáo: chú thích mã nguồn; dòng bắt đầu bằng '%' là chưa đạt ngưỡng
verilator_coverage coverage.dat --annotate annotated --annotate-all --annotate-min 1
echo "Bao cao chu thich nam trong: $OUT/annotated"
