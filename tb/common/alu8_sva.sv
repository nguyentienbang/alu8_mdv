// ============================================================================
// File    : tb/common/alu8_sva.sv
// Mô tả   : Assertion (SVA) kiểm tra giao thức + cờ, và "cover property" đo
//           độ phủ kịch bản thời gian. Gắn vào DUT bằng lệnh bind (cuối file)
//           -> không phải sửa RTL.
// ============================================================================
`timescale 1ns/1ps
module alu8_sva
  import alu8_defs_pkg::*;
(
  input logic       clk, rst_n,
  input logic       valid_i,
  input logic [3:0] op_i,
  input logic [7:0] a_i, b_i,
  input logic       valid_o,
  input logic [7:0] y_o,
  input logic       c_o, z_o, n_o, v_o, err_o
);

  default clocking cb @(posedge clk); endclocking
  default disable iff (!rst_n);

  // ---------------- A. Giao thức ----------------
  // A1: có valid_i thì chu kỳ sau phải có valid_o (độ trễ đúng 1)
  a_latency    : assert property ( valid_i |=>  valid_o)
                 else $error("[SVA] A1: valid_o khong len sau valid_i");
  // A2: không có valid_i thì chu kỳ sau không được có valid_o
  a_no_spurious: assert property (!valid_i |=> !valid_o)
                 else $error("[SVA] A2: valid_o xuat hien khong co nguyen nhan");
  // A3: đầu ra không được mang giá trị X/Z khi valid_o = 1
  a_no_x       : assert property (valid_o |-> !$isunknown({y_o,c_o,z_o,n_o,v_o,err_o}))
                 else $error("[SVA] A3: dau ra co X/Z");

  // ---------------- B. Tính nhất quán của cờ ----------------
  a_zero_flag  : assert property (valid_o && !err_o |-> z_o == (y_o == 8'd0))
                 else $error("[SVA] B1: co Z sai");
  a_neg_flag   : assert property (valid_o && !err_o |-> n_o == y_o[7])
                 else $error("[SVA] B2: co N sai");
  a_err_clean  : assert property (valid_o && err_o |-> (y_o == 8'd0) && !(c_o|z_o|n_o|v_o))
                 else $error("[SVA] B3: lenh du tru nhung y/co khac 0");
  // V chỉ được bật với lệnh số học
  a_v_arith    : assert property (valid_o && v_o |->
                   $past(op_i) inside {OP_ADD, OP_SUB, OP_INC, OP_DEC})
                 else $error("[SVA] B4: co V bat voi lenh khong phai so hoc");

  // ---------------- C. Cover property (độ phủ assertion/kịch bản) ----------------
  c_back2back  : cover property (valid_i ##1 valid_i ##1 valid_i);   // 3 lệnh liền nhau
  c_gap        : cover property (valid_i ##1 !valid_i ##1 valid_i);  // có 1 chu kỳ nghỉ
  c_err_then_ok: cover property (valid_o && err_o ##1 valid_o && !err_o);
  c_ovf_add    : cover property (valid_i && op_i == OP_ADD ##1 v_o);
  c_ovf_dec    : cover property (valid_i && op_i == OP_DEC ##1 v_o);

endmodule : alu8_sva

// Gắn checker vào MỌI instance của module alu8
bind alu8 alu8_sva u_alu8_sva (.*);
