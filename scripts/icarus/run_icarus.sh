#!/usr/bin/env bash
# ============================================================================
# File    : scripts/icarus/run_icarus.sh
# Mô tả   : Chạy testbench directed (bước 4) và kiểm tra vét cạn bằng Icarus.
# Dùng    : bash scripts/icarus/run_icarus.sh [directed|exhaustive] [BUGS=0|1]
# ============================================================================
set -e
WHAT=${1:-directed}; BUGS=${2:-0}
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
OUT=$ROOT/build/icarus; mkdir -p "$OUT"; cd "$OUT"
DEFS=""; [ "$BUGS" = "1" ] && DEFS="-DBUG_DEC_OVF -DBUG_SUB_BORROW"
RTL="$ROOT/rtl/alu8_defs_pkg.sv $ROOT/rtl/alu8.sv"
case $WHAT in
  directed)
    iverilog -g2012 $DEFS -o directed.vvp $RTL $ROOT/tb/01_directed/tb_alu8_directed.sv
    vvp -n directed.vvp
    echo "Xem song: gtkwave $OUT/tb_alu8_directed.vcd" ;;
  exhaustive)
    iverilog -g2012 $DEFS -o exhaustive.vvp $RTL $ROOT/tb/common/alu8_ref_pkg.sv \
             $ROOT/tb/check/tb_exhaustive.sv
    vvp -n exhaustive.vvp | tail -12 ;;
  *) echo "Dung: $0 [directed|exhaustive] [0|1]"; exit 1 ;;
esac
