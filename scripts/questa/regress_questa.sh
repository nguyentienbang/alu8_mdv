#!/usr/bin/env bash
# ============================================================================
# File    : scripts/questa/regress_questa.sh
# Mô tả   : BƯỚC 9 - Hồi quy trên Questa: nhiều test x nhiều seed, sau đó GỘP
#           (merge) mọi file UCDB và xuất báo cáo văn bản + HTML.
# Dùng    : bash scripts/questa/regress_questa.sh "random corner" "1 2 3 4 5" 1000
# ============================================================================
set -e
TESTS=${1:-"random corner"}
SEEDS=${2:-"1 2 3 4 5"}
N=${3:-1000}
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
OUT=$ROOT/build/questa
rm -rf "$OUT" && mkdir -p "$OUT"

for t in $TESTS; do
  for s in $SEEDS; do
    echo "=== Chay TEST=$t SEED=$s ==="
    bash "$ROOT/scripts/questa/run_questa.sh" "$t" "$s" "$N" 0
  done
done

# Gộp độ phủ của mọi lần chạy
vcover merge -out "$OUT/cov/merged.ucdb" "$OUT"/cov/*_s*.ucdb

# Báo cáo
vcover report -summary              "$OUT/cov/merged.ucdb" > "$OUT/summary.txt"
vcover report -details -cvg         "$OUT/cov/merged.ucdb" > "$OUT/functional.txt"
vcover report -details -code bcesft "$OUT/cov/merged.ucdb" > "$OUT/code.txt"
vcover report -details -assert -directive "$OUT/cov/merged.ucdb" > "$OUT/assert.txt"
# Báo cáo HTML (cú pháp có thể khác nhẹ giữa các phiên bản Questa)
vcover report -html -htmldir "$OUT/html" -details "$OUT/cov/merged.ucdb" || true

# Bảng PASS/FAIL
echo "========== KET QUA HOI QUY =========="
grep -H -E "TEST PASSED|TEST FAILED" "$OUT"/logs/*_s*.log | sed 's#.*/##'
echo "Bao cao: $OUT/summary.txt , $OUT/html/index.html"
