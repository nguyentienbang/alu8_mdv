# ============================================================================
# File    : tb/05_cocotb/test_alu8.py
# Mô tả   : Testbench MDV bằng cocotb (Python) - chạy với Icarus Verilog (miễn phí)
#           Cấu trúc giống hệt bản SystemVerilog: generator -> driver -> DUT ->
#           monitor -> scoreboard + coverage.
#
#  Biến môi trường:
#     N                  : số giao dịch (mặc định 1000)
#     COCOTB_RANDOM_SEED : seed ngẫu nhiên (cocotb tự đặt cho module random)
#     RESULTS_DIR        : nơi ghi file độ phủ (mặc định ./results)
# ============================================================================
import os
import random

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import FallingEdge, RisingEdge, ReadOnly, ClockCycles
from cocotb.queue import Queue
from cocotb_coverage.coverage import coverage_db

from alu8_model import AluTxn, alu8_ref, OP
from alu8_coverage import Alu8Coverage, ITEMS, item_pct, total_pct, holes

CORNERS = [0x00, 0x01, 0x7F, 0x80, 0xFF]


# --------------------------------------------------------------------------
# 1. Generator: 2 chiến lược kích thích (tương đương alu8_txn / alu8_corner_txn)
# --------------------------------------------------------------------------
def gen_random():
    """Ngẫu nhiên có ràng buộc: 90% lệnh hợp lệ, 10% mã dự trữ; a, b đều."""
    op = random.randint(0, 12) if random.random() < 0.9 else random.randint(13, 15)
    idle = 0 if random.random() < 0.7 else random.randint(1, 3)
    return AluTxn(op=op, a=random.randint(0, 255), b=random.randint(0, 255)), idle


def corner_val():
    """50% giá trị biên (mỗi giá trị 10%), 50% giá trị thường."""
    if random.random() < 0.5:
        return random.choice(CORNERS)
    return random.choice([random.randint(0x02, 0x7E), random.randint(0x81, 0xFE)])


def gen_corner():
    t, idle = gen_random()
    t.a, t.b = corner_val(), corner_val()
    if random.random() < 0.2:          # 20%: a == b
        t.b = t.a
    return t, idle


GENERATORS = {"random": gen_random, "corner": gen_corner}


# --------------------------------------------------------------------------
# 2. Driver: đổi tín hiệu ở cạnh XUỐNG của clk
# --------------------------------------------------------------------------
async def driver(dut, queue: Queue):
    while True:
        t, idle = await queue.get()
        if t is None:                      # tín hiệu kết thúc
            await FallingEdge(dut.clk)
            dut.valid_i.value = 0
            return
        for _ in range(idle):
            await FallingEdge(dut.clk)
            dut.valid_i.value = 0
        await FallingEdge(dut.clk)
        dut.valid_i.value = 1
        dut.op_i.value = t.op
        dut.a_i.value = t.a
        dut.b_i.value = t.b


# --------------------------------------------------------------------------
# 3. Monitor: sau cạnh lên + ReadOnly, đầu ra vừa chốt là kết quả của đầu vào
#    đang giữ trên bus (driver chỉ đổi đầu vào ở cạnh xuống).
# --------------------------------------------------------------------------
async def monitor(dut, callbacks):
    idle_cnt = 0
    while True:
        await RisingEdge(dut.clk)
        await ReadOnly()
        if not dut.rst_n.value:
            idle_cnt = 0
            continue
        if dut.valid_o.value == 1:
            t = AluTxn(op=int(dut.op_i.value), a=int(dut.a_i.value), b=int(dut.b_i.value),
                       gap=idle_cnt,
                       y=int(dut.y_o.value), c=int(dut.c_o.value), z=int(dut.z_o.value),
                       n=int(dut.n_o.value), v=int(dut.v_o.value), err=int(dut.err_o.value))
            for cb in callbacks:
                cb(t)
            idle_cnt = 0
        elif idle_cnt < 15:
            idle_cnt += 1


# --------------------------------------------------------------------------
# 4. Scoreboard
# --------------------------------------------------------------------------
class Scoreboard:
    def __init__(self, log):
        self.log = log
        self.n_checked = 0
        self.n_errors = 0
        self.first_errors = []

    def check(self, t: AluTxn):
        self.n_checked += 1
        exp = alu8_ref(t.op, t.a, t.b)
        if t.result() != exp:
            self.n_errors += 1
            msg = f"MISMATCH {t} | REF y={exp[0]:02x} CZNVE={''.join(map(str, exp[1:]))}"
            if self.n_errors <= 10:
                self.log.error(msg)
                self.first_errors.append(msg)


# --------------------------------------------------------------------------
# 5. Thân test chung
# --------------------------------------------------------------------------
async def run_test(dut, strategy: str):
    n_txn = int(os.environ.get("N", "1000"))
    seed = os.environ.get("COCOTB_RANDOM_SEED", "?")
    out_dir = os.environ.get("RESULTS_DIR", "results")
    os.makedirs(out_dir, exist_ok=True)
    tag = f"{strategy}_s{seed}"

    cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())

    scb = Scoreboard(dut._log)
    cov = Alu8Coverage()
    progress = []                                  # (số giao dịch, % độ phủ)

    def cov_cb(t):
        cov.sample(t)
        if cov.n_sampled % 50 == 0:
            progress.append((cov.n_sampled, total_pct()))

    # Reset
    dut.rst_n.value = 0
    dut.valid_i.value = 0
    dut.op_i.value = 0
    dut.a_i.value = 0
    dut.b_i.value = 0
    await ClockCycles(dut.clk, 3)
    await FallingEdge(dut.clk)
    dut.rst_n.value = 1

    cocotb.start_soon(monitor(dut, [scb.check, cov_cb]))
    q = Queue()
    drv = cocotb.start_soon(driver(dut, q))
    gen = GENERATORS[strategy]
    for _ in range(n_txn):
        await q.put(gen())
    await q.put((None, 0))
    await drv
    await ClockCycles(dut.clk, 3)

    # ---------------- Báo cáo ----------------
    log = dut._log
    log.info("----------------- FUNCTIONAL COVERAGE -----------------")
    log.info(f"COVSUM cg_alu            {total_pct():6.2f}")
    for it in ITEMS:
        log.info(f"COVSUM cg_alu.{it:<10s} {item_pct(it):6.2f}")
    for it in ITEMS:
        h = holes(it)
        if h:
            log.info(f"HOLES  {it}: {len(h)} bin -> {h[:6]}{' ...' if len(h) > 6 else ''}")
    log.info(f"TEST {tag}: checked={scb.n_checked} errors={scb.n_errors}")

    # Lưu dữ liệu cho bước phân tích / gộp độ phủ
    coverage_db.export_to_yaml(filename=os.path.join(out_dir, f"cov_{tag}.yml"))
    with open(os.path.join(out_dir, f"progress_{tag}.csv"), "w") as f:
        f.write("n_txn,coverage\n")
        for n, p in progress:
            f.write(f"{n},{p:.2f}\n")
    with open(os.path.join(out_dir, f"summary_{tag}.txt"), "w") as f:
        f.write(f"test={strategy} seed={seed} n={n_txn} checked={scb.n_checked} "
                f"errors={scb.n_errors} coverage={total_pct():.2f}\n")
        for it in ITEMS:
            f.write(f"COVSUM cg_alu.{it} {item_pct(it):.2f}\n")
        for e in scb.first_errors:
            f.write(e + "\n")

    assert scb.n_checked == n_txn, f"Chi kiem tra {scb.n_checked}/{n_txn} giao dich"
    assert scb.n_errors == 0, f"Co {scb.n_errors} giao dich sai"


@cocotb.test()
async def test_random(dut):
    """Ngẫu nhiên có ràng buộc thuần."""
    await run_test(dut, "random")


@cocotb.test()
async def test_corner(dut):
    """Thiên về giá trị biên để đóng lỗ hổng độ phủ."""
    await run_test(dut, "corner")
