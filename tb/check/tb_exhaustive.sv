// ============================================================================
// File    : tb/check/tb_exhaustive.sv
// Mô tả   : Kiểm tra VÉT CẠN 16 x 256 x 256 = 1.048.576 tổ hợp, so sánh RTL với
//           mô hình tham chiếu alu8_ref(). ALU 8-bit đủ nhỏ để làm việc này;
//           ta dùng nó để kiểm tra chéo chính mô hình tham chiếu.
//           Chạy được với Icarus Verilog 12, Verilator 5 và mọi tool thương mại.
// ============================================================================
`timescale 1ns/1ps
module tb_exhaustive;
  import alu8_ref_pkg::*;

  logic clk = 0, rst_n = 0;
  logic valid_i = 0;
  logic [3:0] op_i = 0;
  logic [7:0] a_i = 0, b_i = 0;
  logic valid_o;
  logic [7:0] y_o;
  logic c_o, z_o, n_o, v_o, err_o;

  alu8 dut (.*);

  always #5 clk = ~clk;

  alu8_res_t exp_r;
  int errors = 0;
  int checked = 0;

  initial begin
    repeat (2) @(posedge clk);
    rst_n = 1;
    for (int op = 0; op < 16; op++)
      for (int a = 0; a < 256; a++)
        for (int b = 0; b < 256; b++) begin
          @(negedge clk);
          valid_i = 1; op_i = op[3:0]; a_i = a[7:0]; b_i = b[7:0];
          @(negedge clk);                       // kết quả đã chốt ở cạnh lên
          exp_r = alu8_ref(op[3:0], a[7:0], b[7:0]);
          checked++;
          if ({y_o, c_o, z_o, n_o, v_o, err_o} !== exp_r) begin
            errors++;
            if (errors <= 10)
              $display("MISMATCH %s a=%h b=%h : DUT y=%h CZNVE=%b%b%b%b%b | REF y=%h CZNVE=%b%b%b%b%b",
                       op_name(op[3:0]), a[7:0], b[7:0], y_o, c_o, z_o, n_o, v_o, err_o,
                       exp_r.y, exp_r.c, exp_r.z, exp_r.n, exp_r.v, exp_r.err);
          end
        end
    $display("EXHAUSTIVE: checked=%0d errors=%0d -> %s", checked, errors,
             (errors == 0) ? "PASS" : "FAIL");
    $finish;
  end
endmodule
