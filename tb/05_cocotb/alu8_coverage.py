# ============================================================================
# File    : tb/05_cocotb/alu8_coverage.py
# Mô tả   : Mô hình độ phủ chức năng bằng cocotb-coverage.
#           Tên mục (cg_alu.cp_op, cg_alu.x_op_a, ...) GIỐNG HỆT covergroup
#           SystemVerilog trong tb/03_mdv/alu8_tb_pkg.sv -> dùng chung vPlan.
# ============================================================================
from cocotb_coverage.coverage import CoverPoint, CoverCross, coverage_db, coverage_section
from alu8_model import OP, op_name

OP_BINS   = ["ADD", "SUB", "AND", "OR", "XOR", "NOT", "SHL", "SHR", "SAR",
             "ROL", "ROR", "INC", "DEC", "RSV"]
VAL_BINS  = ["zero", "one", "max_pos", "min_neg", "all_ones", "pos", "neg"]
FLAG_BINS = ["clr", "set"]
LOGIC_OPS = ["AND", "OR", "XOR", "NOT"]
UNARY_OPS = ["NOT", "SHL", "SHR", "SAR", "ROL", "ROR", "INC", "DEC", "RSV"]
NON_ARITH = ["AND", "OR", "XOR", "NOT", "SHL", "SHR", "SAR", "ROL", "ROR"]

# Danh sách mục độ phủ "lá" (dùng khi tính % và in báo cáo)
ITEMS = ["cp_op", "cp_a", "cp_b", "cp_c", "cp_z", "cp_n", "cp_v", "x_op_a", "x_op_b", "x_op_c", "x_op_z",
         "x_op_n", "x_op_v", "cp_sub_eq", "cp_gap", "cp_op_seq"]


def val_bin(x: int) -> str:
    """Phân loại giá trị 8 bit vào các bin giống coverpoint cp_a / cp_b."""
    return {0x00: "zero", 0x01: "one", 0x7F: "max_pos", 0x80: "min_neg",
            0xFF: "all_ones"}.get(x, "pos" if x < 0x80 else "neg")


def flag(x: int) -> str:
    return "set" if x else "clr"


class Alu8Coverage:
    """Bọc hàm sample() có gắn các coverpoint/cross."""

    def __init__(self):
        self.prev_op = None
        self.n_sampled = 0

    def seq_bin(self, op: int) -> str:
        p = self.prev_op
        if p is None:
            return "none"
        if p == OP["ADD"] and op == OP["SUB"]:
            return "add_then_sub"
        if p in (OP["ADD"], OP["SUB"]) and op in (OP["AND"], OP["OR"], OP["XOR"]):
            return "arith_to_logic"
        if p >= 13 and op <= 12:
            return "rsv_then_legal"
        return "other"

    def sample(self, t):
        seq = self.seq_bin(t.op)
        _sample(t, seq)
        self.prev_op = t.op
        self.n_sampled += 1


# ---- Định nghĩa các mục độ phủ (decorator) ----
@coverage_section(
    CoverPoint("cg_alu.cp_op", xf=lambda t, s: op_name(t.op), bins=OP_BINS),
    CoverPoint("cg_alu.cp_a",  xf=lambda t, s: val_bin(t.a),  bins=VAL_BINS),
    CoverPoint("cg_alu.cp_b",  xf=lambda t, s: val_bin(t.b),  bins=VAL_BINS),
    CoverPoint("cg_alu.cp_c", xf=lambda t, s: flag(t.c), bins=FLAG_BINS),
    CoverPoint("cg_alu.cp_z", xf=lambda t, s: flag(t.z), bins=FLAG_BINS),
    CoverPoint("cg_alu.cp_n", xf=lambda t, s: flag(t.n), bins=FLAG_BINS),
    CoverPoint("cg_alu.cp_v", xf=lambda t, s: flag(t.v), bins=FLAG_BINS),
    # Cross: None = "mọi giá trị" (wildcard) trong ign_bins
    CoverCross("cg_alu.x_op_a", items=["cg_alu.cp_op", "cg_alu.cp_a"],
               ign_bins=[("RSV", None)]),
    CoverCross("cg_alu.x_op_b", items=["cg_alu.cp_op", "cg_alu.cp_b"],
               ign_bins=[(o, None) for o in UNARY_OPS]),
    CoverCross("cg_alu.x_op_c", items=["cg_alu.cp_op", "cg_alu.cp_c"],
               ign_bins=[(o, "set") for o in LOGIC_OPS] + [("RSV", None)]),
    CoverCross("cg_alu.x_op_z", items=["cg_alu.cp_op", "cg_alu.cp_z"],
               ign_bins=[("RSV", None)]),
    CoverCross("cg_alu.x_op_n", items=["cg_alu.cp_op", "cg_alu.cp_n"],
               ign_bins=[("SHR", "set"), ("RSV", None)]),
    CoverCross("cg_alu.x_op_v", items=["cg_alu.cp_op", "cg_alu.cp_v"],
               ign_bins=[(o, "set") for o in NON_ARITH] + [("RSV", None)]),
    CoverPoint("cg_alu.cp_sub_eq",
               xf=lambda t, s: ("equal" if t.a == t.b else "differ") if t.op == OP["SUB"] else "na",
               bins=["equal", "differ"]),
    CoverPoint("cg_alu.cp_gap",
               xf=lambda t, s: {0: "b2b", 1: "gap1", 2: "gap2_3", 3: "gap2_3"}.get(t.gap, "other"),
               bins=["b2b", "gap1", "gap2_3"]),
    CoverPoint("cg_alu.cp_op_seq", xf=lambda t, s: s,
               bins=["add_then_sub", "arith_to_logic", "rsv_then_legal"]),
)
def _sample(t, seq):
    pass


def item_pct(name: str) -> float:
    return coverage_db["cg_alu." + name].cover_percentage


def total_pct() -> float:
    """Độ phủ tổng = trung bình các mục (giống cách SV tính covergroup)."""
    return sum(item_pct(i) for i in ITEMS) / len(ITEMS)


def holes(name: str):
    """Liệt kê các bin CHƯA được chạm (lỗ hổng độ phủ) của 1 mục."""
    item = coverage_db["cg_alu." + name]
    return [b for b, hits in item.detailed_coverage.items() if hits == 0]
