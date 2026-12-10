// ============================================================================
// File    : tb/03_mdv/alu8_tb_pkg.sv
// Mô tả   : BƯỚC 6-9 - Testbench phân lớp (layered) phục vụ MDV:
//             alu8_txn         : giao dịch + ràng buộc ngẫu nhiên
//             alu8_corner_txn  : giao dịch thiên về giá trị biên (đóng lỗ hổng)
//             alu8_generator   : sinh giao dịch theo "bản mẫu" (blueprint)
//             alu8_driver      : chuyển giao dịch thành tín hiệu
//             alu8_monitor     : quan sát tín hiệu -> dựng lại giao dịch
//             alu8_scoreboard  : so sánh với mô hình tham chiếu
//             alu8_coverage    : MÔ HÌNH ĐỘ PHỦ CHỨC NĂNG (covergroup)
//             alu8_env         : gom tất cả, chạy và báo cáo
// ============================================================================
`timescale 1ns/1ps
package alu8_tb_pkg;
  import alu8_defs_pkg::*;
  import alu8_ref_pkg::*;

  // ==========================================================================
  // 1. Giao dịch
  // ==========================================================================
  class alu8_txn;
    // ---- Trường kích thích (được random hóa) ----
    rand logic [3:0]  op;
    rand logic [7:0]  a, b;
    rand int unsigned idle;        // số chu kỳ nghỉ trước khi gửi
    // ---- Trường do monitor điền ----
    int unsigned gap;              // số chu kỳ nghỉ quan sát được
    logic [7:0]  y;
    logic        c, z, n, v, err;

    constraint c_op   { op   dist { [0:12] :/ 90, [13:15] :/ 10 }; }
    constraint c_idle { idle dist { 0 :/ 70, [1:3] :/ 30 }; }

    virtual function alu8_txn copy();
      alu8_txn t = new();
      t.op = op; t.a = a; t.b = b; t.idle = idle;
      return t;
    endfunction

    function string sprint();
      return $sformatf("%s a=%h b=%h -> y=%h CZNVE=%b%b%b%b%b",
                       op_name(op), a, b, y, c, z, n, v, err);
    endfunction
  endclass

  // ==========================================================================
  // 2. Giao dịch "góc" (corner) - kế thừa và THÊM ràng buộc
  //    Dùng ở bước đóng độ phủ (coverage closure).
  // ==========================================================================
  class alu8_corner_txn extends alu8_txn;
    rand bit same_ab;

    // Tăng xác suất các giá trị biên của a và b
    constraint c_corner_a {
      a dist { 8'h00 := 10, 8'h01 := 10, 8'h7F := 10, 8'h80 := 10, 8'hFF := 10,
               [8'h02:8'h7E] :/ 25, [8'h81:8'hFE] :/ 25 };
    }
    constraint c_corner_b {
      b dist { 8'h00 := 10, 8'h01 := 10, 8'h7F := 10, 8'h80 := 10, 8'hFF := 10,
               [8'h02:8'h7E] :/ 25, [8'h81:8'hFE] :/ 25 };
    }
    // 20% trường hợp a == b (bắt lỗi kiểu "<=" thay cho "<")
    constraint c_same { same_ab dist { 1 := 20, 0 := 80 };
                        same_ab -> (b == a);
                        solve same_ab before a, b; }
  endclass

  // ==========================================================================
  // 3. Generator: randomize "bản mẫu" rồi gửi bản sao qua mailbox
  //    Đổi bản mẫu (blueprint) = đổi chiến lược kích thích mà không sửa env.
  // ==========================================================================
  class alu8_generator;
    alu8_txn             blueprint;
    mailbox #(alu8_txn)  gen2drv;
    int unsigned         n_txn = 1000;

    function new(mailbox #(alu8_txn) m);
      gen2drv   = m;
      blueprint = new();
    endfunction

    task run();
      repeat (n_txn) begin
        if (!blueprint.randomize()) $fatal(1, "[GEN] randomize() that bai");
        gen2drv.put(blueprint.copy());
      end
    endtask
  endclass

  // ==========================================================================
  // 4. Driver: giao dịch -> tín hiệu (đổi dữ liệu ở cạnh xuống của clk)
  // ==========================================================================
  class alu8_driver;
    virtual alu8_if      vif;
    mailbox #(alu8_txn)  gen2drv;
    int unsigned         n_driven;

    function new(virtual alu8_if vif, mailbox #(alu8_txn) m);
      this.vif = vif; gen2drv = m;
    endfunction

    task run();
      alu8_txn t;
      vif.idle();
      forever begin
        gen2drv.get(t);
        repeat (t.idle) begin              // chèn chu kỳ nghỉ
          @(negedge vif.clk);
          vif.valid_i = 1'b0;
        end
        @(negedge vif.clk);
        vif.valid_i = 1'b1;
        vif.op_i    = t.op;
        vif.a_i     = t.a;
        vif.b_i     = t.b;
        n_driven++;
        if (gen2drv.num() == 0) begin      // hết việc -> hạ valid
          @(negedge vif.clk);
          vif.valid_i = 1'b0;
        end
      end
    endtask
  endclass

  // ==========================================================================
  // 5. Monitor: CHỈ quan sát, không lái tín hiệu.
  //    Độ phủ phải lấy mẫu từ những gì DUT THỰC SỰ nhận được (monitor),
  //    không phải từ những gì generator "định" gửi.
  // ==========================================================================
  class alu8_monitor;
    virtual alu8_if      vif;
    mailbox #(alu8_txn)  mon2scb;
    mailbox #(alu8_txn)  mon2cov;

    function new(virtual alu8_if vif, mailbox #(alu8_txn) s, mailbox #(alu8_txn) c);
      this.vif = vif; mon2scb = s; mon2cov = c;
    endfunction

    task run();
      alu8_txn     inflight[$];            // giao dịch đã vào, chờ kết quả
      alu8_txn     t;
      int unsigned idle_cnt = 0;
      forever begin
        @(vif.mon_cb);
        if (!vif.mon_cb.rst_n) begin inflight.delete(); idle_cnt = 0; continue; end

        // (a) Đầu ra ở chu kỳ này thuộc về giao dịch vào ở chu kỳ trước
        if (vif.mon_cb.valid_o) begin
          if (inflight.size() == 0)
            $error("[MON] valid_o = 1 nhung khong co giao dich nao dang cho");
          else begin
            t     = inflight.pop_front();
            t.y   = vif.mon_cb.y_o;
            t.c   = vif.mon_cb.c_o;  t.z = vif.mon_cb.z_o;
            t.n   = vif.mon_cb.n_o;  t.v = vif.mon_cb.v_o;
            t.err = vif.mon_cb.err_o;
            mon2scb.put(t);
            mon2cov.put(t);
          end
        end

        // (b) Đầu vào ở chu kỳ này
        if (vif.mon_cb.valid_i) begin
          t     = new();
          t.op  = vif.mon_cb.op_i;
          t.a   = vif.mon_cb.a_i;
          t.b   = vif.mon_cb.b_i;
          t.gap = idle_cnt;
          inflight.push_back(t);
          idle_cnt = 0;
        end else if (idle_cnt < 15) idle_cnt++;
      end
    endtask
  endclass

  // ==========================================================================
  // 6. Scoreboard: so sánh kết quả DUT với mô hình tham chiếu
  // ==========================================================================
  class alu8_scoreboard;
    mailbox #(alu8_txn) mon2scb;
    int unsigned n_checked, n_errors;

    function new(mailbox #(alu8_txn) m); mon2scb = m; endfunction

    task run();
      alu8_txn   t;
      alu8_res_t exp_r;
      forever begin
        mon2scb.get(t);
        exp_r = alu8_ref(t.op, t.a, t.b);
        n_checked++;
        if ({t.y, t.c, t.z, t.n, t.v, t.err} !== exp_r) begin
          n_errors++;
          if (n_errors <= 20)
            $error("[SCB] MISMATCH %s | REF y=%h CZNVE=%b%b%b%b%b", t.sprint(),
                   exp_r.y, exp_r.c, exp_r.z, exp_r.n, exp_r.v, exp_r.err);
        end
      end
    endtask
  endclass

  // ==========================================================================
  // 7. FUNCTIONAL COVERAGE - MDV
  //    Compatible approach for QuestaSim 10.2c
  // ==========================================================================
  class alu8_coverage;
    mailbox #(alu8_txn) mon2cov;
    int unsigned        n_sampled;

    // ------------------------------------------------------------
    // Covergroup: pass individual signals instead of transaction
    // ------------------------------------------------------------
    covergroup cg_alu with function sample(
      input logic [3:0] op,
      input logic [7:0] a,
      input logic [7:0] b,
      input logic c,
      input logic z,
      input logic n,
      input logic v,
      input int unsigned gap
    );

      option.per_instance = 1;
      option.name = "cg_alu";

      // F1: All operation codes
      cp_op: coverpoint op {
        bins add = {OP_ADD};
        bins sub = {OP_SUB};
        bins and_ = {OP_AND};
        bins or_  = {OP_OR};
        bins xor_ = {OP_XOR};
        bins not_ = {OP_NOT};
        bins shl  = {OP_SHL};
        bins shr  = {OP_SHR};
        bins sar  = {OP_SAR};
        bins rol  = {OP_ROL};
        bins ror  = {OP_ROR};
        bins inc  = {OP_INC};
        bins dec  = {OP_DEC};
        bins rsv  = {[13:15]};
      }

      // F2: Operand A
      cp_a: coverpoint a {
        bins zero     = {8'h00};
        bins one      = {8'h01};
        bins max_pos  = {8'h7F};
        bins min_neg  = {8'h80};
        bins all_ones = {8'hFF};
        bins pos      = {[8'h02:8'h7E]};
        bins neg      = {[8'h81:8'hFE]};
      }

      // F2: Operand B
      cp_b: coverpoint b {
        bins zero     = {8'h00};
        bins one      = {8'h01};
        bins max_pos  = {8'h7F};
        bins min_neg  = {8'h80};
        bins all_ones = {8'hFF};
        bins pos      = {[8'h02:8'h7E]};
        bins neg      = {[8'h81:8'hFE]};
      }

      // Output flags
      cp_c: coverpoint c {
        bins clr = {0};
        bins set = {1};
      }

      cp_z: coverpoint z {
        bins clr = {0};
        bins set = {1};
      }

      cp_n: coverpoint n {
        bins clr = {0};
        bins set = {1};
      }

      cp_v: coverpoint v {
        bins clr = {0};
        bins set = {1};
      }

      // F2: Operation x Operand A
      x_op_a: cross cp_op, cp_a {
        ignore_bins rsv = binsof(cp_op.rsv);
      }

      // F2: Operation x Operand B
      x_op_b: cross cp_op, cp_b {
        ignore_bins unary = binsof(cp_op) intersect
          {OP_NOT, OP_SHL, OP_SHR, OP_SAR,
           OP_ROL, OP_ROR, OP_INC, OP_DEC, [13:15]};
      }

      // F3: Carry flag
      x_op_c: cross cp_op, cp_c {
        ignore_bins logic_c1 =
          binsof(cp_op) intersect
          {OP_AND, OP_OR, OP_XOR, OP_NOT}
          && binsof(cp_c.set);

        ignore_bins rsv = binsof(cp_op.rsv);
      }

      // F3: Zero flag
      x_op_z: cross cp_op, cp_z {
        ignore_bins rsv = binsof(cp_op.rsv);
      }

      // F3: Negative flag
      x_op_n: cross cp_op, cp_n {
        ignore_bins shr_n1 =
          binsof(cp_op.shr) && binsof(cp_n.set);

        ignore_bins rsv = binsof(cp_op.rsv);
      }

      // F3: Overflow flag
      x_op_v: cross cp_op, cp_v {
        ignore_bins non_arith_v1 =
          binsof(cp_op) intersect
          {OP_AND, OP_OR, OP_XOR, OP_NOT,
           OP_SHL, OP_SHR, OP_SAR, OP_ROL, OP_ROR}
          && binsof(cp_v.set);

        ignore_bins rsv = binsof(cp_op.rsv);
      }

      // F4: SUB with A == B
      cp_sub_eq: coverpoint (a == b) iff (op == OP_SUB) {
        bins equal = {1};
        bins differ = {0};
      }

      // F5: Protocol gap
      cp_gap: coverpoint gap {
        bins b2b    = {0};
        bins gap1   = {1};
        bins gap2_3 = {[2:3]};
      }

      // F6: Operation transition
      cp_op_seq: coverpoint op {
        bins add_then_sub =
          (OP_ADD => OP_SUB);

        bins arith_to_logic =
          (OP_ADD, OP_SUB => OP_AND, OP_OR, OP_XOR);

        bins rsv_then_legal =
          ([13:15] => [0:12]);
      }

    endgroup

    // ------------------------------------------------------------
    // Constructor
    // ------------------------------------------------------------
    function new(mailbox #(alu8_txn) m);
      mon2cov = m;
      cg_alu = new();
      n_sampled = 0;
    endfunction

    // ------------------------------------------------------------
    // Sampling process
    // ------------------------------------------------------------
    task run();
      alu8_txn t;

      forever begin
        mon2cov.get(t);

        cg_alu.sample(
          t.op,
          t.a,
          t.b,
          t.c,
          t.z,
          t.n,
          t.v,
          t.gap
        );

        n_sampled++;
      end
    endtask

    // ------------------------------------------------------------
    // Coverage report
    // ------------------------------------------------------------
    function void report();

      $display("----------------- FUNCTIONAL COVERAGE -----------------");

      $display("COVSUM cg_alu            %6.2f",
               cg_alu.get_inst_coverage());

      $display("COVSUM cg_alu.cp_op      %6.2f",
               cg_alu.cp_op.get_inst_coverage());

      $display("COVSUM cg_alu.cp_a       %6.2f",
               cg_alu.cp_a.get_inst_coverage());

      $display("COVSUM cg_alu.cp_b       %6.2f",
               cg_alu.cp_b.get_inst_coverage());

      $display("COVSUM cg_alu.cp_c       %6.2f",
               cg_alu.cp_c.get_inst_coverage());

      $display("COVSUM cg_alu.cp_z       %6.2f",
               cg_alu.cp_z.get_inst_coverage());

      $display("COVSUM cg_alu.cp_n       %6.2f",
               cg_alu.cp_n.get_inst_coverage());

      $display("COVSUM cg_alu.cp_v       %6.2f",
               cg_alu.cp_v.get_inst_coverage());

      $display("COVSUM cg_alu.x_op_a     %6.2f",
               cg_alu.x_op_a.get_inst_coverage());

      $display("COVSUM cg_alu.x_op_b     %6.2f",
               cg_alu.x_op_b.get_inst_coverage());

      $display("COVSUM cg_alu.x_op_c     %6.2f",
               cg_alu.x_op_c.get_inst_coverage());

      $display("COVSUM cg_alu.x_op_z     %6.2f",
               cg_alu.x_op_z.get_inst_coverage());

      $display("COVSUM cg_alu.x_op_n     %6.2f",
               cg_alu.x_op_n.get_inst_coverage());

      $display("COVSUM cg_alu.x_op_v     %6.2f",
               cg_alu.x_op_v.get_inst_coverage());

      $display("COVSUM cg_alu.cp_sub_eq  %6.2f",
               cg_alu.cp_sub_eq.get_inst_coverage());

      $display("COVSUM cg_alu.cp_gap     %6.2f",
               cg_alu.cp_gap.get_inst_coverage());

      $display("COVSUM cg_alu.cp_op_seq  %6.2f",
               cg_alu.cp_op_seq.get_inst_coverage());

      $display("--------------------------------------------------------");

    endfunction

  endclass


  // ==========================================================================
  // 8. Environment: khởi tạo, nối dây, chạy, báo cáo
  // ==========================================================================
  class alu8_env;
    virtual alu8_if     vif;
    mailbox #(alu8_txn) gen2drv, mon2scb, mon2cov;
    alu8_generator      gen;
    alu8_driver         drv;
    alu8_monitor        mon;
    alu8_scoreboard     scb;
    alu8_coverage       cov;

    function new(virtual alu8_if vif);
      this.vif = vif;
      gen2drv = new(); mon2scb = new(); mon2cov = new();
      gen = new(gen2drv);
      drv = new(vif, gen2drv);
      mon = new(vif, mon2scb, mon2cov);
      scb = new(mon2scb);
      cov = new(mon2cov);
    endfunction

    task run();
      fork
        gen.run();
        drv.run();
        mon.run();
        scb.run();
        cov.run();
      join_none
      // Chờ tới khi scoreboard kiểm xong mọi giao dịch (có watchdog)
      fork begin
        fork
          wait (scb.n_checked == gen.n_txn && cov.n_sampled == gen.n_txn);
          begin #(gen.n_txn * 100 + 1000); $error("[ENV] TIMEOUT"); end
        join_any
        disable fork;                      // chỉ hủy 2 nhánh chờ ở trên
      end join
    endtask

    function void report(string test_name);
      cov.report();
      $display("TEST %s : driven=%0d checked=%0d errors=%0d", test_name,
               drv.n_driven, scb.n_checked, scb.n_errors);
      if (scb.n_errors == 0 && scb.n_checked == gen.n_txn)
        $display("*** TEST PASSED ***");
      else
        $display("*** TEST FAILED ***");
    endfunction
  endclass

endpackage : alu8_tb_pkg
