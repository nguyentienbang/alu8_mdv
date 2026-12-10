#!/usr/bin/env python3
# ============================================================================
# File    : tb/05_cocotb/run_regression.py
# Mô tả   : BƯỚC 9 - Chạy hồi quy (regression) nhiều test x nhiều seed,
#           GỘP độ phủ (merge) của mọi lần chạy, in bảng kết quả và vẽ biểu đồ.
#           Tương đương: vsim nhiều seed + "vcover merge" (Questa) hoặc
#           xrun nhiều seed + "imc merge" (Xcelium).
# Dùng    : python3 run_regression.py --tests random,corner --seeds 1-5 --n 1000
#           python3 run_regression.py --bugs 1 ...      (RTL có lỗi cài sẵn)
# ============================================================================
import argparse
import ast
import glob
import os
import shutil
import subprocess
import sys

import yaml

from alu8_coverage import ITEMS

HERE = os.path.dirname(os.path.abspath(__file__))


def parse_seeds(s):
    if "-" in s:
        lo, hi = s.split("-")
        return list(range(int(lo), int(hi) + 1))
    return [int(x) for x in s.split(",")]


def run_one(test, seed, n, bugs, out_dir):
    """Chạy 1 lần mô phỏng bằng make; trả về True nếu PASS."""
    env = dict(os.environ, RESULTS_DIR=out_dir)
    cmd = ["make", f"TEST=test_{test}", f"SEED={seed}", f"N={n}", f"BUGS={bugs}"]
    os.makedirs(out_dir, exist_ok=True)
    with open(os.path.join(out_dir, "sim.log"), "w") as log:
        p = subprocess.run(cmd, cwd=HERE, env=env, stdout=log, stderr=subprocess.STDOUT)
    # cocotb ghi kết quả vào results.xml; make trả về 0 kể cả khi test fail
    # nên đọc summary để biết số lỗi
    summ = glob.glob(os.path.join(out_dir, "summary_*.txt"))
    if not summ:
        return False, "khong co summary (xem sim.log)"
    first = open(summ[0]).readline()
    fields = dict(kv.split("=") for kv in first.split())
    return int(fields["errors"]) == 0 and p.returncode == 0, first.strip()


def load_hits(yml_file):
    """Đọc file YAML của cocotb-coverage -> {item: {bin: hits}}."""
    data = yaml.safe_load(open(yml_file))
    out = {}
    for it in ITEMS:
        bins = data["cg_alu." + it]["bins:_hits"]
        out[it] = {str(k): v for k, v in bins.items()}
    return out


def merge(hit_list):
    """Gộp: cộng số lần chạm của từng bin qua mọi lần chạy."""
    merged = {it: {} for it in ITEMS}
    for h in hit_list:
        for it in ITEMS:
            for b, v in h[it].items():
                merged[it][b] = merged[it].get(b, 0) + v
    return merged


def pct(hits_of_item):
    bins = list(hits_of_item.values())
    return 100.0 * sum(1 for v in bins if v > 0) / len(bins)


def total(merged):
    return sum(pct(merged[it]) for it in ITEMS) / len(ITEMS)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--tests", default="random,corner")
    ap.add_argument("--seeds", default="1-5")
    ap.add_argument("--n", type=int, default=1000)
    ap.add_argument("--bugs", type=int, default=0)
    ap.add_argument("--out", default="regress")
    args = ap.parse_args()

    out_root = os.path.join(HERE, args.out + ("_bugs" if args.bugs else ""))
    shutil.rmtree(out_root, ignore_errors=True)
    rows, hit_list, cumulative = [], [], []

    for test in args.tests.split(","):
        for seed in parse_seeds(args.seeds):
            d = os.path.join(out_root, f"{test}_s{seed}")
            ok, info = run_one(test, seed, args.n, args.bugs, d)
            yml = glob.glob(os.path.join(d, "cov_*.yml"))
            if yml:
                hit_list.append(load_hits(yml[0]))
                cumulative.append((f"{test}_s{seed}", total(merge(hit_list))))
            rows.append((test, seed, "PASS" if ok else "FAIL", info))
            print(f"[{'PASS' if ok else 'FAIL'}] {test:7s} seed={seed:<3d} {info}")

    merged = merge(hit_list)
    print("\n================ DO PHU SAU KHI GOP (MERGED) ================")
    with open(os.path.join(out_root, "merged_summary.txt"), "w") as f:
        f.write(f"COVSUM cg_alu {total(merged):.2f}\n")
        print(f"COVSUM cg_alu            {total(merged):6.2f}")
        for it in ITEMS:
            f.write(f"COVSUM cg_alu.{it} {pct(merged[it]):.2f}\n")
            print(f"COVSUM cg_alu.{it:<10s} {pct(merged[it]):6.2f}")
    print("\n---------------- LO HONG CON LAI (HOLES) ----------------")
    for it in ITEMS:
        h = [ast.literal_eval(b) if b.startswith("(") else b
             for b, v in merged[it].items() if v == 0]
        if h:
            print(f"{it}: {h}")
    with open(os.path.join(out_root, "cumulative.csv"), "w") as f:
        f.write("run,cumulative_coverage\n")
        for r, c in cumulative:
            f.write(f"{r},{c:.2f}\n")
    n_fail = sum(1 for r in rows if r[2] == "FAIL")
    print(f"\nTONG KET: {len(rows)} lan chay, {len(rows) - n_fail} PASS, {n_fail} FAIL")
    print(f"Ket qua luu tai: {out_root}")
    return 1 if n_fail else 0


if __name__ == "__main__":
    sys.exit(main())
