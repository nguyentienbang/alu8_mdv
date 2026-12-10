// ============================================================================
// File    : rtl/alu8_defs_pkg.sv
// Mô tả   : Package định nghĩa mã lệnh (opcode) của ALU 8-bit.
//           Dùng chung cho RTL và testbench để tránh "lệch" định nghĩa.
// ============================================================================
`timescale 1ns/1ps
package alu8_defs_pkg;

  // Mã lệnh 4 bit -> tối đa 16 lệnh; 13 lệnh hợp lệ, 3 mã dự trữ (13..15)
  typedef enum logic [3:0] {
    OP_ADD = 4'd0,   // y = a + b               (C = nhớ,  V = tràn có dấu)
    OP_SUB = 4'd1,   // y = a - b               (C = mượn, V = tràn có dấu)
    OP_AND = 4'd2,   // y = a & b
    OP_OR  = 4'd3,   // y = a | b
    OP_XOR = 4'd4,   // y = a ^ b
    OP_NOT = 4'd5,   // y = ~a
    OP_SHL = 4'd6,   // y = a << 1              (C = a[7])
    OP_SHR = 4'd7,   // y = a >> 1  (logic)     (C = a[0])
    OP_SAR = 4'd8,   // y = a >>> 1 (số học)    (C = a[0])
    OP_ROL = 4'd9,   // xoay trái 1 bit         (C = a[7])
    OP_ROR = 4'd10,  // xoay phải 1 bit         (C = a[0])
    OP_INC = 4'd11,  // y = a + 1               (C = nhớ,  V = tràn có dấu)
    OP_DEC = 4'd12   // y = a - 1               (C = mượn, V = tràn có dấu)
    // 4'd13, 4'd14, 4'd15 : dự trữ -> err_o = 1
  } opcode_e;

endpackage : alu8_defs_pkg
