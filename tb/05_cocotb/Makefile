# ============================================================================
# File    : tb/05_cocotb/Makefile
# Mô tả   : Chạy testbench cocotb với Icarus Verilog.
# Dùng    :
#   make                                  # test_random, N=1000, seed ngẫu nhiên
#   make TEST=test_corner N=3000 SEED=7   # test biên, 3000 giao dịch, seed 7
#   make BUGS=1 TEST=test_corner          # bật 2 lỗi cài sẵn trong RTL
# Lưu ý  : Mỗi lần gọi make chỉ chạy 1 test (độ phủ của cocotb-coverage là
#          biến toàn cục, chạy 2 test chung 1 lần sẽ bị cộng dồn).
# ============================================================================
SIM            ?= icarus
TOPLEVEL_LANG  ?= verilog
TEST           ?= test_random
N              ?= 1000
BUGS           ?= 0

ROOT := $(abspath ../..)
VERILOG_SOURCES = $(ROOT)/rtl/alu8_defs_pkg.sv $(ROOT)/rtl/alu8.sv
COCOTB_TOPLEVEL     = alu8
COCOTB_TEST_MODULES = test_alu8
COCOTB_TEST_FILTER  = $(TEST)
COMPILE_ARGS       += -g2012

# Thư mục build riêng cho bản RTL có lỗi / không lỗi (tránh dùng nhầm bản cũ)
ifeq ($(BUGS),1)
  COMPILE_ARGS += -DBUG_DEC_OVF -DBUG_SUB_BORROW
  SIM_BUILD    = sim_build_bugs
else
  SIM_BUILD    = sim_build
endif

ifneq ($(SEED),)
  export COCOTB_RANDOM_SEED = $(SEED)
endif
export N

include $(shell cocotb-config --makefiles)/Makefile.sim
