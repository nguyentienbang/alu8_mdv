#!/usr/bin/env python3
# ============================================================================
# File    : scripts/slang_check.py
# Mô tả   : Kiểm tra cú pháp + ngữ nghĩa SystemVerilog (kể cả class, covergroup,
#           SVA, UVM) bằng trình biên dịch mã nguồn mở "slang" qua gói pyslang.
#           Hữu ích khi CHƯA có simulator thương mại: bắt lỗi trước khi lên lab.
# Cài     : pip install pyslang
# Dùng    : python3 scripts/slang_check.py <các file .sv> --top <module_top>
#   Ví dụ (testbench MDV):
#     python3 scripts/slang_check.py rtl/alu8_defs_pkg.sv rtl/alu8.sv \
#        tb/common/alu8_ref_pkg.sv tb/common/alu8_if.sv tb/common/alu8_sva.sv \
#        tb/03_mdv/alu8_tb_pkg.sv tb/03_mdv/tb_alu8_mdv.sv --top tb_alu8_mdv
#   Với UVM (tải mã nguồn: git clone https://github.com/accellera-official/uvm-core):
#     python3 scripts/slang_check.py --timescale=1ns/1ps +incdir+uvm-core/src \
#        uvm-core/src/uvm_pkg.sv <các file> --top tb_top_uvm
# ============================================================================
import sys
import pyslang

args = "slang " + " ".join(sys.argv[1:])
d = pyslang.driver.Driver()
d.addStandardArgs()
opts = pyslang.driver.CommandLineOptions()
if not d.parseCommandLine(args, opts) or not d.processOptions():
    sys.exit(2)
d.parseAllSources()
comp = d.createCompilation()
d.reportCompilation(comp, False)
d.reportDiagnostics(False)
# Kết quả nằm ở dòng cuối: "Build succeeded: 0 errors, N warnings"
