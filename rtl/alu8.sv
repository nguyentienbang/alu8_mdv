// ============================================================================
// File    : rtl/alu8.sv
// Mô tả   : ALU 8-bit có thanh ghi đầu ra (độ trễ 1 chu kỳ), 13 lệnh + cờ C/Z/N/V.
//
//  Giao thức:
//    - Cạnh lên clk, nếu valid_i = 1 thì ALU chốt kết quả của (op_i, a_i, b_i).
//    - Chu kỳ kế tiếp: valid_o = 1 và y_o/c_o/z_o/n_o/v_o/err_o hợp lệ.
//    - valid_i có thể liên tục (back-to-back) hoặc có chu kỳ nghỉ.
//    - rst_n tích cực mức thấp, bất đồng bộ.
//
//  Lỗi cài sẵn để luyện tập (bật bằng macro khi biên dịch):
//    +define+BUG_DEC_OVF    : lệnh DEC quên bật cờ V khi a = 8'h80
//    +define+BUG_SUB_BORROW : lệnh SUB tính cờ mượn bằng (a <= b) thay vì (a < b)
// ============================================================================
`timescale 1ns/1ps
module alu8
  import alu8_defs_pkg::*;
(
  input  logic       clk,
  input  logic       rst_n,
  // ---- Cổng vào ----
  input  logic       valid_i,
  input  logic [3:0] op_i,
  input  logic [7:0] a_i,
  input  logic [7:0] b_i,
  // ---- Cổng ra (trễ 1 chu kỳ) ----
  output logic       valid_o,
  output logic [7:0] y_o,
  output logic       c_o,     // Carry / Borrow / bit bị dịch ra
  output logic       z_o,     // Zero
  output logic       n_o,     // Negative (= bit 7 của kết quả)
  output logic       v_o,     // oVerflow (tràn số có dấu)
  output logic       err_o    // Mã lệnh không hợp lệ
);

  // --------------------------------------------------------------------------
  // 1) Phần tổ hợp: tính kết quả và cờ
  // --------------------------------------------------------------------------
  logic [8:0] sum9;            // kết quả 9 bit (bit 8 = nhớ/mượn)
  logic [7:0] y_d;
  logic       c_d, z_d, n_d, v_d, err_d;

  always_comb begin
    // Giá trị mặc định -> tránh sinh latch
    sum9  = 9'd0;
    y_d   = 8'd0;
    c_d   = 1'b0;
    v_d   = 1'b0;
    err_d = 1'b0;

    case (op_i)
      OP_ADD: begin
        sum9 = {1'b0, a_i} + {1'b0, b_i};
        y_d  = sum9[7:0];
        c_d  = sum9[8];
        // Tràn có dấu: hai toán hạng cùng dấu nhưng kết quả khác dấu
        v_d  = (a_i[7] == b_i[7]) && (y_d[7] != a_i[7]);
      end
      OP_SUB: begin
        sum9 = {1'b0, a_i} - {1'b0, b_i};
        y_d  = sum9[7:0];
`ifdef BUG_SUB_BORROW
        c_d  = (a_i <= b_i);                 // LỖI: sai khi a == b
`else
        c_d  = (a_i <  b_i);                 // mượn khi a < b (không dấu)
`endif
        // Tràn có dấu: hai toán hạng khác dấu và kết quả khác dấu với a
        v_d  = (a_i[7] != b_i[7]) && (y_d[7] != a_i[7]);
      end
      OP_AND: y_d = a_i & b_i;
      OP_OR : y_d = a_i | b_i;
      OP_XOR: y_d = a_i ^ b_i;
      OP_NOT: y_d = ~a_i;
      OP_SHL: begin y_d = {a_i[6:0], 1'b0};    c_d = a_i[7]; end
      OP_SHR: begin y_d = {1'b0, a_i[7:1]};    c_d = a_i[0]; end
      OP_SAR: begin y_d = {a_i[7], a_i[7:1]};  c_d = a_i[0]; end
      OP_ROL: begin y_d = {a_i[6:0], a_i[7]};  c_d = a_i[7]; end
      OP_ROR: begin y_d = {a_i[0], a_i[7:1]};  c_d = a_i[0]; end
      OP_INC: begin
        sum9 = {1'b0, a_i} + 9'd1;
        y_d  = sum9[7:0];
        c_d  = sum9[8];                      // nhớ khi a = 8'hFF
        v_d  = (a_i == 8'h7F);               // +127 + 1 -> tràn
      end
      OP_DEC: begin
        sum9 = {1'b0, a_i} - 9'd1;
        y_d  = sum9[7:0];
        c_d  = sum9[8];                      // mượn khi a = 8'h00
`ifdef BUG_DEC_OVF
        v_d  = 1'b0;                         // LỖI: quên trường hợp a = 8'h80
`else
        v_d  = (a_i == 8'h80);               // -128 - 1 -> tràn
`endif
      end
      default: begin                         // mã 13..15: dự trữ
        err_d = 1'b1;
      end
    endcase
  end

  // Cờ Z, N chỉ có nghĩa khi lệnh hợp lệ
  assign z_d = (!err_d) && (y_d == 8'd0);
  assign n_d = (!err_d) && y_d[7];

  // --------------------------------------------------------------------------
  // 2) Phần tuần tự: thanh ghi đầu ra
  // --------------------------------------------------------------------------
  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      valid_o <= 1'b0;
      y_o     <= 8'd0;
      {c_o, z_o, n_o, v_o, err_o} <= 5'b0;
    end else begin
      valid_o <= valid_i;
      if (valid_i) begin
        y_o   <= y_d;
        c_o   <= c_d;
        z_o   <= z_d;
        n_o   <= n_d;
        v_o   <= v_d;
        err_o <= err_d;
      end
    end
  end

endmodule : alu8
