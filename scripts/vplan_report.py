#!/usr/bin/env python3
# ============================================================================
# File    : scripts/vplan_report.py
# Mô tả   : BƯỚC 10 - "Annotate" vPlan: đọc kế hoạch kiểm chứng (plan/vplan.csv)
#           và các dòng "COVSUM <mục> <%>" (từ log mô phỏng SystemVerilog của BẤT
#           KỲ simulator nào, hoặc từ merged_summary.txt của luồng cocotb), rồi
#           tính % hoàn thành cho từng tính năng trong vPlan.
#           Đây là phiên bản thu nhỏ của vManager (Cadence) / Questa VRM / Verdi
#           Planner: nối "kế hoạch" với "số đo".
# Dùng    : python3 scripts/vplan_report.py plan/vplan.csv <file_log_hoac_summary>
# ============================================================================
import csv
import re
import sys


def read_covsum(path):
    cov = {}
    pat = re.compile(r"COVSUM\s+(\S+)\s+([\d.]+)")
    with open(path, errors="ignore") as f:
        for line in f:
            m = pat.search(line)
            if m:
                cov[m.group(1)] = float(m.group(2))
    return cov


def main():
    plan_file, cov_file = sys.argv[1], sys.argv[2]
    cov = read_covsum(cov_file)
    rows = list(csv.DictReader(open(plan_file)))

    print(f"{'ID':<6}{'Tinh nang':<34}{'Loai':<12}{'Dat':>8}{'Muc tieu':>10}  Trang thai")
    print("-" * 84)
    n_func = n_done = 0
    for r in rows:
        items = r["Coverage items"].split(";")
        goal = float(r["Goal"])
        if r["Metric"] == "Functional":
            vals = [cov.get(i) for i in items]
            if None in vals:
                got, status = "  --", "THIEU SO LIEU"
            else:
                g = sum(vals) / len(vals)
                got = f"{g:7.2f}%"
                status = "DONG (closed)" if g >= goal else "CON LO HONG"
                n_func += 1
                n_done += g >= goal
        else:
            got, status = "  --", "xem bao cao tool (assertion/code/check)"
        print(f"{r['ID']:<6}{r['Feature'][:33]:<34}{r['Metric']:<12}{got:>8}{goal:>9.0f}%  {status}")
    print("-" * 84)
    if n_func:
        print(f"Muc chuc nang da dong: {n_done}/{n_func}")


if __name__ == "__main__":
    main()
