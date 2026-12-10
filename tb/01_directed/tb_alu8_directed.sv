// ============================================================================
// File    : tb/01_directed/tb_alu8_directed.sv
// Mô tả   : BƯỚC 4 - Testbench "directed" (định hướng) kiểu truyền thống.
//           Kỹ sư tự nghĩ ra từng phép thử và tự tính kết quả mong đợi bằng tay.
//           Chạy được trên Icarus Verilog 12, Verilator 5 và các tool thương mại.
// ============================================================================
`timescale 1ns/1ps
module tb_alu8_directed;
  import alu8_defs_pkg::*;

  // ---------------- 1. Khai báo tín hiệu ----------------
  logic       clk = 1'b0;
  logic       rst_n;
  logic       valid_i;
  logic [3:0] op_i;
  logic [7:0] a_i, b_i;
  logic       valid_o;
  logic [7:0] y_o;
  logic       c_o, z_o, n_o, v_o, err_o;

  int n_pass = 0, n_fail = 0;

  // ---------------- 2. Gắn DUT ----------------
  alu8 dut (.*);

  // ---------------- 3. Tạo xung clock 100 MHz ----------------
  always #5 clk = ~clk;

  // ---------------- 4. Task: gửi 1 lệnh và kiểm tra ----------------
  //   exp_flags = {C, Z, N, V, ERR}
  task automatic run_op(input logic [3:0] op, input logic [7:0] a, input logic [7:0] b,
                        input logic [7:0] exp_y, input logic [4:0] exp_flags,
                        input string name);
    @(negedge clk);                 // đổi dữ liệu ở cạnh xuống -> tránh race
    valid_i = 1'b1; op_i = op; a_i = a; b_i = b;
    @(negedge clk);                 // cạnh lên ở giữa đã chốt kết quả
    valid_i = 1'b0;
    if (valid_o === 1'b1 && y_o === exp_y && {c_o,z_o,n_o,v_o,err_o} === exp_flags) begin
      n_pass++;
      $display("[PASS] %-22s a=%h b=%h -> y=%h CZNVE=%b", name, a, b, y_o,
               {c_o,z_o,n_o,v_o,err_o});
    end else begin
      n_fail++;
      $display("[FAIL] %-22s a=%h b=%h -> y=%h CZNVE=%b (mong doi y=%h CZNVE=%b)",
               name, a, b, y_o, {c_o,z_o,n_o,v_o,err_o}, exp_y, exp_flags);
    end
  endtask

  // ---------------- 5. Kịch bản kiểm tra ----------------
  initial begin
    // Dump sóng để xem bằng GTKWave (Icarus) ; tool thương mại có cơ chế riêng
    $dumpfile("tb_alu8_directed.vcd");
    $dumpvars(0, tb_alu8_directed);

    rst_n = 1'b0; valid_i = 1'b0; op_i = '0; a_i = '0; b_i = '0;
    repeat (3) @(posedge clk);
    rst_n = 1'b1;

    //      op      a      b      y mong doi  CZNVE      tên phép thử
    run_op(OP_ADD, 8'h03, 8'h04, 8'h07,     5'b00000, "ADD 3+4");
    run_op(OP_ADD, 8'hFF, 8'h01, 8'h00,     5'b11000, "ADD nho + zero");
    run_op(OP_ADD, 8'h7F, 8'h01, 8'h80,     5'b00110, "ADD tran duong");
    run_op(OP_SUB, 8'h05, 8'h03, 8'h02,     5'b00000, "SUB 5-3");
    run_op(OP_SUB, 8'h03, 8'h05, 8'hFE,     5'b10100, "SUB muon");
    run_op(OP_AND, 8'hF0, 8'h3C, 8'h30,     5'b00000, "AND");
    run_op(OP_OR , 8'hF0, 8'h0F, 8'hFF,     5'b00100, "OR");
    run_op(OP_XOR, 8'hAA, 8'hAA, 8'h00,     5'b01000, "XOR bang nhau -> 0");
    run_op(OP_NOT, 8'h0F, 8'h00, 8'hF0,     5'b00100, "NOT");
    run_op(OP_SHL, 8'h81, 8'h00, 8'h02,     5'b10000, "SHL bit7 ra C");
    run_op(OP_SHR, 8'h81, 8'h00, 8'h40,     5'b10000, "SHR bit0 ra C");
    run_op(OP_SAR, 8'h82, 8'h00, 8'hC1,     5'b00100, "SAR giu dau");
    run_op(OP_ROL, 8'h81, 8'h00, 8'h03,     5'b10000, "ROL");
    run_op(OP_ROR, 8'h81, 8'h00, 8'hC0,     5'b10100, "ROR");
    run_op(OP_INC, 8'hFF, 8'h00, 8'h00,     5'b11000, "INC FF -> 00");
    run_op(OP_DEC, 8'h00, 8'h00, 8'hFF,     5'b10100, "DEC 00 -> FF");
    run_op(4'd13,  8'h12, 8'h34, 8'h00,     5'b00001, "Ma lenh du tru");
    repeat (3) @(posedge clk);      // chờ thêm vài chu kỳ cho assertion kịp đánh giá

    $display("==================================================");
    $display(" KET QUA DIRECTED TEST: %0d PASS, %0d FAIL", n_pass, n_fail);
    $display("==================================================");
    $finish;
  end
endmodule
