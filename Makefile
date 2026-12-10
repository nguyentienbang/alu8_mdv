# ============================================================================
# File    : Makefile (thư mục gốc)
# Mô tả   : Lối tắt cho luồng MÃ NGUỒN MỞ (Icarus, Verilator, cocotb).
#   make lint         : kiểm tra cú pháp RTL bằng Verilator
#   make directed     : bước 4  - testbench directed (Icarus)
#   make codecov      : bước 4  - đo độ phủ CODE của test directed (Verilator)
#   make exhaustive   : kiểm tra vét cạn RTL vs mô hình tham chiếu (Icarus)
#   make cocotb       : bước 12 - 1 test cocotb (TEST=test_random|test_corner, N, SEED)
#   make regress      : bước 9  - hồi quy cocotb 2 test x 5 seed + gộp độ phủ
#   make vplan        : bước 10 - đối chiếu độ phủ đã gộp với vPlan
#   make clean
# Thêm BUGS=1 để bật 2 lỗi cài sẵn trong RTL.
# ============================================================================
BUGS ?= 0
TEST ?= test_random
N    ?= 1000
SEED ?= 1

.PHONY: lint directed codecov exhaustive cocotb regress vplan clean

lint:
	verilator --lint-only -Wall rtl/alu8_defs_pkg.sv rtl/alu8.sv --top-module alu8

directed:
	bash scripts/icarus/run_icarus.sh directed $(BUGS)

codecov:
	bash scripts/verilator/run_verilator_cov.sh

exhaustive:
	bash scripts/icarus/run_icarus.sh exhaustive $(BUGS)

cocotb:
	$(MAKE) -C tb/05_cocotb TEST=$(TEST) N=$(N) SEED=$(SEED) BUGS=$(BUGS)

regress:
	cd tb/05_cocotb && python3 run_regression.py --tests random,corner --seeds 1-5 --n $(N) --bugs $(BUGS)

vplan:
	python3 scripts/vplan_report.py plan/vplan.csv tb/05_cocotb/regress/merged_summary.txt

clean:
	rm -rf build tb/05_cocotb/sim_build* tb/05_cocotb/results* tb/05_cocotb/regress* \
	       tb/05_cocotb/__pycache__ tb/05_cocotb/results.xml
