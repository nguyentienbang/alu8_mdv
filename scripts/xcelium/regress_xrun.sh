#!/usr/bin/env bash
# ============================================================================
# File    : scripts/xcelium/regress_xrun.sh
# Mô tả   : Hồi quy trên Xcelium + gộp độ phủ bằng IMC (Integrated Metrics Center).
#           Muốn quản lý theo vPlan có giao diện: nạp cov_work vào vManager.
# Dùng    : bash scripts/xcelium/regress_xrun.sh "random corner" "1 2 3 4 5" 1000
# ============================================================================
set -e
TESTS=${1:-"random corner"}; SEEDS=${2:-"1 2 3 4 5"}; N=${3:-1000}
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
OUT=$ROOT/build/xcelium
rm -rf "$OUT" && mkdir -p "$OUT"

for t in $TESTS; do
  for s in $SEEDS; do
    bash "$ROOT/scripts/xcelium/run_xrun.sh" "$t" "$s" "$N"
  done
done

cd "$OUT"
# Script lệnh cho IMC chạy ở chế độ batch
cat > imc_merge.tcl <<'EOF'
merge cov_work/scope/*_s* -out merged -overwrite
load cov_work/scope/merged
report -summary -out summary.txt
report -detail -metrics covergroup -out functional.txt
EOF
imc -exec imc_merge.tcl -logfile imc.log
echo "Mo giao dien: imc -load cov_work/scope/merged"
grep -H -E "TEST PASSED|TEST FAILED" logs/*.log | sed 's#.*/##'
