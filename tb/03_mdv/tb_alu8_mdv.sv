// ============================================================================
// File    : tb/03_mdv/tb_alu8_mdv.sv
// Mô tả   : Top testbench MDV. Chọn test bằng plusarg:
//             +TEST=random   : ngẫu nhiên có ràng buộc thuần (mặc định)
//             +TEST=corner   : thiên về giá trị biên (đóng lỗ hổng độ phủ)
//             +N=<số>        : số giao dịch (mặc định 1000)
//           Seed: dùng tùy chọn của simulator (-sv_seed / -svseed / +ntb_random_seed)
// ============================================================================
`timescale 1ns/1ps
module tb_alu8_mdv;
  import alu8_tb_pkg::*;

  logic clk = 1'b0;
  always #5 clk = ~clk;                     // 100 MHz

  alu8_if vif (clk);

  // DUT - assertion alu8_sva được gắn tự động nhờ lệnh bind trong alu8_sva.sv
  alu8 dut (
    .clk    (clk),         .rst_n  (vif.rst_n),
    .valid_i(vif.valid_i), .op_i   (vif.op_i),  .a_i(vif.a_i), .b_i(vif.b_i),
    .valid_o(vif.valid_o), .y_o    (vif.y_o),
    .c_o    (vif.c_o),     .z_o    (vif.z_o),   .n_o(vif.n_o), .v_o(vif.v_o),
    .err_o  (vif.err_o)
  );

  initial begin
    alu8_env        env;
    alu8_corner_txn corner;
    string          test;
    int             n;

    test = "random";                            // giá trị mặc định
    n    = 1000;
    void'($value$plusargs("TEST=%s", test));
    void'($value$plusargs("N=%d",    n));

    env = new(vif);
    env.gen.n_txn = n;

    // ---- Chọn chiến lược kích thích bằng cách thay "bản mẫu" ----
    case (test)
      "random": ;                               // giữ alu8_txn mặc định
      "corner": begin corner = new(); env.gen.blueprint = corner; end
      default : $fatal(1, "Khong biet test '%s'", test);
    endcase
    $display("=== Bat dau TEST=%s, N=%0d ===", test, n);

    // ---- Reset ----
    vif.rst_n = 1'b0;
    vif.idle();
    repeat (3) @(posedge clk);
    @(negedge clk) vif.rst_n = 1'b1;

    // ---- Chạy và báo cáo ----
    env.run();
    repeat (5) @(posedge clk);
    env.report(test);
    $finish;
  end
endmodule
