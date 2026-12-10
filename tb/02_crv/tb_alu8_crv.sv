// ============================================================================
// File    : tb/02_crv/tb_alu8_crv.sv
// Mô tả   : BƯỚC 5 - Constrained-Random Verification (CRV) dạng đơn giản nhất:
//             * 1 class giao dịch (transaction) có biến rand + constraint
//             * vòng lặp: randomize -> lái DUT -> so với mô hình tham chiếu
//           Chưa có độ phủ chức năng: ta CHƯA BIẾT đã kiểm tra "đủ" hay chưa.
//  Tool    : Questa / Xcelium / VCS / Riviera-PRO (cần hỗ trợ randomize).
//  Plusarg : +N=<số giao dịch>  (mặc định 1000)
// ============================================================================
`timescale 1ns/1ps
module tb_alu8_crv;
  import alu8_defs_pkg::*;
  import alu8_ref_pkg::*;

  // ---------------- Class giao dịch ----------------
  class alu8_txn;
    rand logic [3:0] op;
    rand logic [7:0] a, b;

    // Ràng buộc: 90% lệnh hợp lệ, 10% mã dự trữ
    constraint c_op {
      op dist { [0:12] :/ 90, [13:15] :/ 10 };
    }

    function string sprint();
      return $sformatf("%s a=%h b=%h", op_name(op), a, b);
    endfunction
  endclass

  // ---------------- Tín hiệu + DUT ----------------
  logic clk = 0, rst_n;
  logic valid_i; logic [3:0] op_i; logic [7:0] a_i, b_i;
  logic valid_o; logic [7:0] y_o; logic c_o, z_o, n_o, v_o, err_o;

  alu8 dut (.*);
  always #5 clk = ~clk;

  // ---------------- Kịch bản ----------------
  initial begin
    alu8_txn   t;
    alu8_res_t exp_r;
    int n_txn, n_err;

    n_txn = 1000; n_err = 0;
    void'($value$plusargs("N=%d", n_txn));
    t = new();

    rst_n = 0; valid_i = 0; op_i = 0; a_i = 0; b_i = 0;
    repeat (3) @(posedge clk);
    rst_n = 1;

    repeat (n_txn) begin
      if (!t.randomize()) $fatal(1, "randomize() that bai");
      @(negedge clk);
      valid_i = 1; op_i = t.op; a_i = t.a; b_i = t.b;
      @(negedge clk);
      valid_i = 0;
      exp_r = alu8_ref(t.op, t.a, t.b);
      if ({y_o, c_o, z_o, n_o, v_o, err_o} !== exp_r) begin
        n_err++;
        $error("MISMATCH %s : DUT y=%h CZNVE=%b%b%b%b%b, REF y=%h CZNVE=%b%b%b%b%b",
               t.sprint(), y_o, c_o, z_o, n_o, v_o, err_o,
               exp_r.y, exp_r.c, exp_r.z, exp_r.n, exp_r.v, exp_r.err);
      end
    end

    $display("CRV: %0d giao dich, %0d loi -> %s", n_txn, n_err, n_err ? "FAIL" : "PASS");
    $finish;
  end
endmodule
