// ============================================================================
// File    : tb/common/alu8_ref_pkg.sv
// Mô tả   : Mô hình tham chiếu (reference model / "golden model") của ALU.
//           Viết ở mức hành vi, KHÁC cách viết với RTL (dùng số nguyên có dấu
//           để tính tràn) -> giảm nguy cơ "sai giống nhau" giữa model và RTL.
// ============================================================================
`timescale 1ns/1ps
package alu8_ref_pkg;
  import alu8_defs_pkg::*;

  // Gói kết quả mong đợi
  typedef struct packed {
    logic [7:0] y;
    logic       c, z, n, v, err;
  } alu8_res_t;

  function automatic alu8_res_t alu8_ref(input logic [3:0] op,
                                         input logic [7:0] a,
                                         input logic [7:0] b);
    alu8_res_t r;
    int ua, ub, sa, sb, s;        // ua/ub: không dấu ; sa/sb: có dấu
    ua = a;  ub = b;
    sa = $signed(a); sb = $signed(b);
    r  = '0;
    case (op)
      OP_ADD: begin r.y = 8'(ua + ub); r.c = (ua + ub) > 255;
                    s = sa + sb;  r.v = (s > 127) || (s < -128); end
      OP_SUB: begin r.y = 8'(ua - ub); r.c = (ua < ub);
                    s = sa - sb;  r.v = (s > 127) || (s < -128); end
      OP_AND: r.y = a & b;
      OP_OR : r.y = a | b;
      OP_XOR: r.y = a ^ b;
      OP_NOT: r.y = ~a;
      OP_SHL: begin r.y = 8'(ua * 2);       r.c = a[7]; end
      OP_SHR: begin r.y = 8'(ua / 2);       r.c = a[0]; end
      OP_SAR: begin r.y = 8'(sa >>> 1);     r.c = a[0]; end
      OP_ROL: begin r.y = {a[6:0], a[7]};   r.c = a[7]; end
      OP_ROR: begin r.y = {a[0], a[7:1]};   r.c = a[0]; end
      OP_INC: begin r.y = 8'(ua + 1); r.c = (ua == 255);
                    s = sa + 1;   r.v = (s > 127); end
      OP_DEC: begin r.y = 8'(ua - 1); r.c = (ua == 0);
                    s = sa - 1;   r.v = (s < -128); end
      default: begin r.err = 1'b1; return r; end    // y = 0, mọi cờ = 0
    endcase
    r.z = (r.y == 8'd0);
    r.n = r.y[7];
    return r;
  endfunction

  // Tên lệnh để in log cho dễ đọc
  function automatic string op_name(input logic [3:0] op);
    case (op)
      OP_ADD: return "ADD";  OP_SUB: return "SUB";  OP_AND: return "AND";
      OP_OR : return "OR";   OP_XOR: return "XOR";  OP_NOT: return "NOT";
      OP_SHL: return "SHL";  OP_SHR: return "SHR";  OP_SAR: return "SAR";
      OP_ROL: return "ROL";  OP_ROR: return "ROR";  OP_INC: return "INC";
      OP_DEC: return "DEC";
      default: return "RSV";
    endcase
  endfunction

endpackage : alu8_ref_pkg
