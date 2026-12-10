// ============================================================================
// File    : scripts/verilator/sim_main.cpp
// Mô tả   : Hàm main C++ cho Verilator. Chạy testbench SystemVerilog (có delay
//           #, @ nhờ --timing) rồi ghi độ phủ code ra file coverage.dat.
//           Biên dịch với: --prefix Vtop  (để class luôn tên là Vtop)
// ============================================================================
#include <memory>
#include "Vtop.h"
#include "verilated.h"
#include "verilated_cov.h"

int main(int argc, char** argv) {
    const std::unique_ptr<VerilatedContext> ctx{new VerilatedContext};
    ctx->commandArgs(argc, argv);                 // nhận +plusargs
    const std::unique_ptr<Vtop> top{new Vtop{ctx.get(), "TOP"}};

    // Vòng lặp mô phỏng hướng sự kiện (dùng cho testbench có --timing)
    while (!ctx->gotFinish()) {
        top->eval();
        if (!top->eventsPending()) break;          // hết sự kiện -> dừng
        ctx->time(top->nextTimeSlot());            // nhảy tới thời điểm kế tiếp
    }
    top->final();

    // Ghi dữ liệu độ phủ (line / toggle / branch ...) ra file
    ctx->coveragep()->write("coverage.dat");
    return 0;
}
