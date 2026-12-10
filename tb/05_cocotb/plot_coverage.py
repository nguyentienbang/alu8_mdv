#!/usr/bin/env python3
# ============================================================================
# File    : tb/05_cocotb/plot_coverage.py
# Mô tả   : Vẽ biểu đồ "độ phủ theo số giao dịch" (coverage closure curve)
#           cho 2 chiến lược random và corner, và biểu đồ độ phủ từng mục.
# Dùng    : python3 plot_coverage.py <thu_muc_ket_qua> <seed> [file_png_dau_ra]
#           (thư mục chứa progress_random_s<seed>.csv, progress_corner_s<seed>.csv)
# ============================================================================
import csv
import sys

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

BLUE, ORANGE = "#257de0", "#f47230"          # màu series 1, 2
INK, INK2, GRID = "#191919", "#666666", "#e3e3e3"


def read_progress(path):
    xs, ys = [], []
    with open(path) as f:
        for row in csv.DictReader(f):
            xs.append(int(row["n_txn"]))
            ys.append(float(row["coverage"]))
    return xs, ys


def style(ax):
    for s in ("top", "right"):
        ax.spines[s].set_visible(False)
    for s in ("left", "bottom"):
        ax.spines[s].set_color(GRID)
    ax.tick_params(colors=INK2, labelsize=9)
    ax.grid(axis="y", color=GRID, linewidth=0.8)
    ax.set_axisbelow(True)


def main():
    d, seed = sys.argv[1], sys.argv[2]
    out = sys.argv[3] if len(sys.argv) > 3 else "coverage_closure.png"
    fig, ax = plt.subplots(figsize=(7.2, 3.6), dpi=200)
    for name, color, label in (("random", BLUE, "random (ngẫu nhiên thuần)"),
                               ("corner", ORANGE, "corner (thiên về giá trị biên)")):
        xs, ys = read_progress(f"{d}/progress_{name}_s{seed}.csv")
        ax.plot(xs, ys, color=color, linewidth=2, label=label)
        ax.annotate(f"{ys[-1]:.1f}%", (xs[-1], ys[-1]), textcoords="offset points",
                    xytext=(4, -10 if name == "random" else 4), fontsize=9, color=INK)
    ax.axhline(100, color=INK2, linewidth=0.8, linestyle="--")
    ax.set_xlabel("Số giao dịch đã chạy", color=INK, fontsize=10)
    ax.set_ylabel("Độ phủ chức năng (%)", color=INK, fontsize=10)
    ax.set_ylim(70, 102)
    style(ax)
    ax.legend(frameon=False, fontsize=9, loc="lower right", labelcolor=INK)
    fig.tight_layout()
    fig.savefig(out)
    print("Da ghi", out)

    # ---- Biểu đồ 2: độ phủ từng mục (đọc summary_*.txt) ----
    vals = {}
    for name in ("random", "corner"):
        vals[name] = {}
        with open(f"{d}/summary_{name}_s{seed}.txt") as f:
            for line in f:
                if line.startswith("COVSUM"):
                    _, item, p = line.split()
                    vals[name][item.replace("cg_alu.", "")] = float(p)
    items = list(vals["random"].keys())
    fig, ax = plt.subplots(figsize=(7.2, 4.6), dpi=200)
    ypos = range(len(items))
    h = 0.38
    ax.barh([y - h / 2 - 0.01 for y in ypos], [vals["random"][i] for i in items], height=h,
            color=BLUE, label="random")
    ax.barh([y + h / 2 + 0.01 for y in ypos], [vals["corner"][i] for i in items], height=h,
            color=ORANGE, label="corner")
    for y, i in zip(ypos, items):
        for name, off in (("random", -h / 2), ("corner", h / 2)):
            r = vals[name][i]
            if r < 100:
                ax.text(r + 1, y + off, f"{r:.0f}%", va="center", fontsize=8, color=INK)
    ax.set_yticks(list(ypos))
    ax.set_yticklabels(items, fontsize=9, color=INK, family="monospace")
    ax.invert_yaxis()
    ax.set_xlim(0, 105)
    ax.set_xlabel("Độ phủ (%)", color=INK, fontsize=10)
    style(ax)
    ax.grid(axis="y", visible=False)
    ax.grid(axis="x", color=GRID, linewidth=0.8)
    ax.legend(frameon=False, fontsize=9, loc="lower left", bbox_to_anchor=(0, 1.0), ncol=2,
              labelcolor=INK)
    fig.tight_layout()
    out2 = out.replace(".png", "_items.png")
    fig.savefig(out2)
    print("Da ghi", out2)


if __name__ == "__main__":
    main()
