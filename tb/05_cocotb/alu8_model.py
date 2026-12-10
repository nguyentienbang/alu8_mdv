# ============================================================================
# File    : tb/05_cocotb/alu8_model.py
# Mô tả   : Mô hình tham chiếu ALU 8-bit bằng Python (tương đương alu8_ref_pkg.sv)
# ============================================================================
from dataclasses import dataclass

OPS = ["ADD", "SUB", "AND", "OR", "XOR", "NOT", "SHL", "SHR", "SAR",
       "ROL", "ROR", "INC", "DEC"]
OP = {name: i for i, name in enumerate(OPS)}      # "ADD" -> 0, ...


def op_name(op: int) -> str:
    return OPS[op] if op < len(OPS) else "RSV"


def to_signed(x: int) -> int:
    """8 bit không dấu -> số nguyên có dấu (-128..127)."""
    return x - 256 if x & 0x80 else x


@dataclass
class AluTxn:
    op: int = 0
    a: int = 0
    b: int = 0
    gap: int = 0            # số chu kỳ nghỉ quan sát được trước giao dịch
    # kết quả (do monitor điền)
    y: int = 0
    c: int = 0
    z: int = 0
    n: int = 0
    v: int = 0
    err: int = 0

    def result(self):
        return (self.y, self.c, self.z, self.n, self.v, self.err)

    def __str__(self):
        return (f"{op_name(self.op)} a={self.a:02x} b={self.b:02x} -> y={self.y:02x} "
                f"CZNVE={self.c}{self.z}{self.n}{self.v}{self.err}")


def alu8_ref(op: int, a: int, b: int):
    """Trả về (y, c, z, n, v, err) mong đợi."""
    sa, sb = to_signed(a), to_signed(b)
    c = v = 0
    if op == OP["ADD"]:
        y = (a + b) & 0xFF; c = int(a + b > 255); v = int(not -128 <= sa + sb <= 127)
    elif op == OP["SUB"]:
        y = (a - b) & 0xFF; c = int(a < b);       v = int(not -128 <= sa - sb <= 127)
    elif op == OP["AND"]: y = a & b
    elif op == OP["OR"]:  y = a | b
    elif op == OP["XOR"]: y = a ^ b
    elif op == OP["NOT"]: y = (~a) & 0xFF
    elif op == OP["SHL"]: y = (a << 1) & 0xFF;          c = a >> 7
    elif op == OP["SHR"]: y = a >> 1;                   c = a & 1
    elif op == OP["SAR"]: y = (sa >> 1) & 0xFF;         c = a & 1
    elif op == OP["ROL"]: y = ((a << 1) | (a >> 7)) & 0xFF; c = a >> 7
    elif op == OP["ROR"]: y = ((a >> 1) | (a << 7)) & 0xFF; c = a & 1
    elif op == OP["INC"]:
        y = (a + 1) & 0xFF; c = int(a == 0xFF); v = int(sa + 1 > 127)
    elif op == OP["DEC"]:
        y = (a - 1) & 0xFF; c = int(a == 0x00); v = int(sa - 1 < -128)
    else:                                       # mã dự trữ
        return (0, 0, 0, 0, 0, 1)
    return (y, c, int(y == 0), y >> 7, v, 0)
