#!/usr/bin/env bash
# ============================================================================
# File    : scripts/vcs/run_vcs.sh
# Mô tả   : Chạy hồi quy MDV trên Synopsys VCS + gộp và báo cáo bằng URG.
# Dùng    : bash scripts/vcs/run_vcs.sh "random corner" "1 2 3" 1000
#   -cm line+cond+fsm+tgl+branch+assert : loại độ phủ code/assertion cần đo
#   -cm_name <tên>                      : tên lần chạy trong simv.vdb
#   Độ phủ chức năng (covergroup) luôn được ghi vào simv.vdb.
# ============================================================================
set -e
TESTS=${1:-"random corner"}; SEEDS=${2:-"1 2 3"}; N=${3:-1000}
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
OUT=$ROOT/build/vcs
rm -rf "$OUT" && mkdir -p "$OUT/logs" && cd "$OUT"
CM="line+cond+fsm+tgl+branch+assert"

# Chỉ đo độ phủ code bên trong DUT
echo "+tree tb_alu8_mdv.dut" > cm_hier.cfg

cd "$ROOT"
vcs -full64 -sverilog -timescale=1ns/1ps \
    -f scripts/filelists/rtl.f -f scripts/filelists/tb_mdv.f -top tb_alu8_mdv \
    -cm $CM -cm_hier "$OUT/cm_hier.cfg" -cm_dir "$OUT/simv.vdb" \
    -o "$OUT/simv" -l "$OUT/logs/compile.log"

for t in $TESTS; do
  for s in $SEEDS; do
    "$OUT/simv" +ntb_random_seed="$s" +TEST="$t" +N="$N" \
        -cm $CM -cm_dir "$OUT/simv.vdb" -cm_name "${t}_s${s}" \
        -l "$OUT/logs/${t}_s${s}.log"
  done
done

# Gộp mọi lần chạy và tạo báo cáo HTML + text
urg -dir "$OUT/simv.vdb" -format both -report "$OUT/urgReport"
echo "Mo $OUT/urgReport/dashboard.html (hoac dashboard.txt)"
