#!/usr/bin/env bash
# ============================================================================
# File    : scripts/questa/run_questa.sh
# Mô tả   : Chạy 1 test của testbench MDV (bước 6-9) trên Siemens Questa,
#           thu độ phủ code + chức năng + assertion vào file UCDB.
# Dùng    : bash scripts/questa/run_questa.sh [TEST] [SEED] [N] [BUGS]
#           vd: bash scripts/questa/run_questa.sh corner 7 2000 0
# Kết quả : build/questa/cov/<TEST>_s<SEED>.ucdb , build/questa/logs/*.log
# ============================================================================
set -e
TEST=${1:-random}; SEED=${2:-1}; N=${3:-1000}; BUGS=${4:-0}
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
OUT=$ROOT/build/questa
mkdir -p "$OUT/cov" "$OUT/logs"
cd "$ROOT"

DEFS=""
[ "$BUGS" = "1" ] && DEFS="+define+BUG_DEC_OVF +define+BUG_SUB_BORROW"

# 1) Thư viện làm việc
[ -d "$OUT/work" ] || vlib "$OUT/work"

# 2) Biên dịch RTL CÓ bật đo độ phủ code:
#    b=branch c=condition e=expression s=statement f=FSM ; t=toggle
vlog -sv -work "$OUT/work" +cover=bcesft $DEFS -f scripts/filelists/rtl.f \
     -l "$OUT/logs/vlog_rtl.log"

# 3) Biên dịch testbench (KHÔNG đo độ phủ code của testbench)
vlog -sv -work "$OUT/work" -f scripts/filelists/tb_mdv.f -l "$OUT/logs/vlog_tb.log"

# 4) Mô phỏng: -coverage bật thu thập; lưu UCDB khi kết thúc
vsim -c -lib "$OUT/work" tb_alu8_mdv -coverage -assertdebug \
     -sv_seed "$SEED" +TEST="$TEST" +N="$N" \
     -l "$OUT/logs/${TEST}_s${SEED}.log" \
     -do "coverage save -onexit $OUT/cov/${TEST}_s${SEED}.ucdb; run -all; quit -f"

# 5) Báo cáo nhanh độ phủ chức năng của lần chạy này
vcover report -details -cvg "$OUT/cov/${TEST}_s${SEED}.ucdb" \
       > "$OUT/logs/${TEST}_s${SEED}_cvg.txt"
grep -E "COVSUM|TEST PASSED|TEST FAILED" "$OUT/logs/${TEST}_s${SEED}.log" || true
