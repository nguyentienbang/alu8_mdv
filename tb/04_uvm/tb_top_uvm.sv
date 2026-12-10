// ============================================================================
// File    : tb/04_uvm/tb_top_uvm.sv
// Mô tả   : Top của testbench UVM. Chọn test bằng +UVM_TESTNAME=...
//             +UVM_TESTNAME=alu8_random_test   (hoặc alu8_corner_test)
//             +N=<số giao dịch>
// ============================================================================
`timescale 1ns/1ps
module tb_top_uvm;
  import uvm_pkg::*;
  import alu8_uvm_pkg::*;

  logic clk = 1'b0;
  always #5 clk = ~clk;

  alu8_if vif (clk);

  alu8 dut (
    .clk    (clk),         .rst_n  (vif.rst_n),
    .valid_i(vif.valid_i), .op_i   (vif.op_i),  .a_i(vif.a_i), .b_i(vif.b_i),
    .valid_o(vif.valid_o), .y_o    (vif.y_o),
    .c_o    (vif.c_o),     .z_o    (vif.z_o),   .n_o(vif.n_o), .v_o(vif.v_o),
    .err_o  (vif.err_o)
  );

  // Reset
  initial begin
    vif.rst_n = 1'b0;
    repeat (3) @(posedge clk);
    @(negedge clk) vif.rst_n = 1'b1;
  end

  initial begin
    // Đưa virtual interface vào config_db cho driver và monitor
    uvm_config_db #(virtual alu8_if)::set(null, "uvm_test_top.env.agt.*", "vif", vif);
    run_test();          // tên test lấy từ +UVM_TESTNAME
  end
endmodule
