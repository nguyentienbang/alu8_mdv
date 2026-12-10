# alu8_mdv — Thực hành Metric-Driven Verification cho ALU 8-bit

Gói mã nguồn đi kèm tài liệu "Thực hành MDV cho ALU 8-bit".

```
alu8_mdv/
├── Makefile                  lối tắt cho luồng mã nguồn mở
├── plan/vplan.csv            kế hoạch kiểm chứng (vPlan)
├── rtl/                      thiết kế: alu8_defs_pkg.sv, alu8.sv
├── tb/
│   ├── common/               mô hình tham chiếu, interface, SVA (dùng chung)
│   ├── 01_directed/          bước 5  - testbench directed
│   ├── check/                bước 6  - kiểm tra vét cạn
│   ├── 02_crv/               bước 7  - constrained random đơn giản
│   ├── 03_mdv/               bước 8-10 - testbench phân lớp + covergroup
│   ├── 04_uvm/               bước 15 - testbench UVM
│   └── 05_cocotb/            bước 12-13 - luồng MDV miễn phí (Python)
└── scripts/                  questa / xcelium / vcs / riviera / verilator / icarus
```

Luồng mã nguồn mở (Ubuntu/WSL2):

```
sudo apt install -y iverilog verilator gtkwave make python3-pip
pip install cocotb cocotb-coverage pyyaml matplotlib
make lint directed codecov exhaustive
make cocotb TEST=test_random N=1000 SEED=1
make regress && make vplan
make regress BUGS=1          # RTL có 2 lỗi cài sẵn
```

Phiên bản đã dùng khi soạn: Icarus Verilog 12.0, Verilator 5.020, cocotb 2.1.0,
cocotb-coverage 2.0, Python 3.13.
