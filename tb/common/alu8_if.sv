// ============================================================================
// File    : tb/common/alu8_if.sv
// Mô tả   : Interface gom toàn bộ tín hiệu của ALU. Testbench dạng class truy
//           cập DUT thông qua "virtual interface" trỏ tới interface này.
// ============================================================================
`timescale 1ns/1ps
interface alu8_if (input logic clk);
  logic       rst_n;
  logic       valid_i;
  logic [3:0] op_i;
  logic [7:0] a_i, b_i;
  logic       valid_o;
  logic [7:0] y_o;
  logic       c_o, z_o, n_o, v_o, err_o;

  // Clocking block cho monitor: lấy mẫu "ngay trước" cạnh lên clk (#1step)
  // -> monitor luôn đọc giá trị ổn định, không bị race với DUT.
  clocking mon_cb @(posedge clk);
    default input #1step;
    input rst_n, valid_i, op_i, a_i, b_i;
    input valid_o, y_o, c_o, z_o, n_o, v_o, err_o;
  endclocking

  // Đưa cổng vào về trạng thái nghỉ
  task automatic idle();
    valid_i <= 1'b0;
    op_i    <= '0;
    a_i     <= '0;
    b_i     <= '0;
  endtask
endinterface : alu8_if
