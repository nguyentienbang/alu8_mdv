// ============================================================================
// File    : tb/04_uvm/alu8_uvm_pkg.sv
// Mô tả   : BƯỚC 11 - Testbench UVM cho ALU 8-bit (cùng mô hình độ phủ với
//           bước 6). Cấu trúc:
//
//   alu8_test_base ── alu8_env ─┬─ alu8_agent ─┬─ sequencer
//                               │              ├─ alu8_driver  ──> vif
//                               │              └─ alu8_monitor <── vif
//                               │                     │ analysis port
//                               ├─ alu8_scoreboard <──┤
//                               └─ alu8_coverage   <──┘ (uvm_subscriber)
// ============================================================================
`timescale 1ns/1ps
package alu8_uvm_pkg;
  import uvm_pkg::*;
  `include "uvm_macros.svh"
  import alu8_defs_pkg::*;
  import alu8_ref_pkg::*;

  // ==========================================================================
  // 1. Sequence item
  // ==========================================================================
  class alu8_item extends uvm_sequence_item;
    rand logic [3:0]  op;
    rand logic [7:0]  a, b;
    rand int unsigned idle;
    int unsigned      gap;
    logic [7:0]       y;
    logic             c, z, n, v, err;

    constraint c_op   { op   dist { [0:12] :/ 90, [13:15] :/ 10 }; }
    constraint c_idle { idle dist { 0 :/ 70, [1:3] :/ 30 }; }

    `uvm_object_utils_begin(alu8_item)
      `uvm_field_int(op,   UVM_ALL_ON)
      `uvm_field_int(a,    UVM_ALL_ON | UVM_HEX)
      `uvm_field_int(b,    UVM_ALL_ON | UVM_HEX)
      `uvm_field_int(idle, UVM_ALL_ON | UVM_NOCOMPARE)
      `uvm_field_int(y,    UVM_ALL_ON | UVM_HEX)
      `uvm_field_int(c,    UVM_ALL_ON)
      `uvm_field_int(z,    UVM_ALL_ON)
      `uvm_field_int(n,    UVM_ALL_ON)
      `uvm_field_int(v,    UVM_ALL_ON)
      `uvm_field_int(err,  UVM_ALL_ON)
    `uvm_object_utils_end

    function new(string name = "alu8_item");
      super.new(name);
    endfunction

    function string convert2string();
      return $sformatf("%s a=%h b=%h -> y=%h CZNVE=%b%b%b%b%b",
                       op_name(op), a, b, y, c, z, n, v, err);
    endfunction
  endclass

  // ==========================================================================
  // 2. Sequences
  // ==========================================================================
  class alu8_random_seq extends uvm_sequence #(alu8_item);
    `uvm_object_utils(alu8_random_seq)
    int unsigned n_txn = 1000;
    function new(string name = "alu8_random_seq"); super.new(name); endfunction

    virtual task body();
      repeat (n_txn) begin
        req = alu8_item::type_id::create("req");
        start_item(req);
        if (!req.randomize()) `uvm_fatal("SEQ", "randomize() that bai")
        finish_item(req);
      end
    endtask
  endclass

  // Sequence "góc": dùng randomize() with {...} để thêm ràng buộc tại chỗ
  class alu8_corner_seq extends alu8_random_seq;
    `uvm_object_utils(alu8_corner_seq)
    function new(string name = "alu8_corner_seq"); super.new(name); endfunction

    virtual task body();
      bit same;
      repeat (n_txn) begin
        req = alu8_item::type_id::create("req");
        start_item(req);
        same = ($urandom_range(99) < 20);             // 20%: a == b
        if (!req.randomize() with {
              a dist { 8'h00 := 10, 8'h01 := 10, 8'h7F := 10, 8'h80 := 10, 8'hFF := 10,
                       [8'h02:8'h7E] :/ 25, [8'h81:8'hFE] :/ 25 };
              b dist { 8'h00 := 10, 8'h01 := 10, 8'h7F := 10, 8'h80 := 10, 8'hFF := 10,
                       [8'h02:8'h7E] :/ 25, [8'h81:8'hFE] :/ 25 };
              same -> (b == a);
            })
          `uvm_fatal("SEQ", "randomize() with that bai")
        finish_item(req);
      end
    endtask
  endclass

  typedef uvm_sequencer #(alu8_item) alu8_sequencer;

  // ==========================================================================
  // 3. Driver
  // ==========================================================================
  class alu8_driver extends uvm_driver #(alu8_item);
    `uvm_component_utils(alu8_driver)
    virtual alu8_if vif;

    function new(string name, uvm_component parent); super.new(name, parent); endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      if (!uvm_config_db #(virtual alu8_if)::get(this, "", "vif", vif))
        `uvm_fatal("NOVIF", "Khong tim thay virtual interface 'vif'")
    endfunction

    task run_phase(uvm_phase phase);
      vif.idle();
      forever begin
        seq_item_port.get_next_item(req);
        repeat (req.idle) begin
          @(negedge vif.clk);
          vif.valid_i = 1'b0;
        end
        @(negedge vif.clk);
        vif.valid_i = 1'b1;
        vif.op_i    = req.op;
        vif.a_i     = req.a;
        vif.b_i     = req.b;
        seq_item_port.item_done();
        // Nếu chu kỳ sau không có item mới thì valid_i sẽ được hạ ở đây
        fork : wait_next
          begin @(negedge vif.clk); vif.valid_i = 1'b0; end
          begin seq_item_port.peek(req); end
        join_any
        disable wait_next;
      end
    endtask
  endclass

  // ==========================================================================
  // 4. Monitor -> analysis port
  // ==========================================================================
  class alu8_monitor extends uvm_monitor;
    `uvm_component_utils(alu8_monitor)
    virtual alu8_if                 vif;
    uvm_analysis_port #(alu8_item)  ap;

    function new(string name, uvm_component parent); super.new(name, parent); endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      ap = new("ap", this);
      if (!uvm_config_db #(virtual alu8_if)::get(this, "", "vif", vif))
        `uvm_fatal("NOVIF", "Khong tim thay virtual interface 'vif'")
    endfunction

    task run_phase(uvm_phase phase);
      alu8_item    inflight[$];
      alu8_item    t;
      int unsigned idle_cnt = 0;
      forever begin
        @(vif.mon_cb);
        if (!vif.mon_cb.rst_n) begin inflight.delete(); idle_cnt = 0; continue; end
        if (vif.mon_cb.valid_o && inflight.size() > 0) begin
          t     = inflight.pop_front();
          t.y   = vif.mon_cb.y_o;  t.c = vif.mon_cb.c_o; t.z = vif.mon_cb.z_o;
          t.n   = vif.mon_cb.n_o;  t.v = vif.mon_cb.v_o; t.err = vif.mon_cb.err_o;
          `uvm_info("MON", t.convert2string(), UVM_HIGH)
          ap.write(t);
        end
        if (vif.mon_cb.valid_i) begin
          t     = alu8_item::type_id::create("t");
          t.op  = vif.mon_cb.op_i; t.a = vif.mon_cb.a_i; t.b = vif.mon_cb.b_i;
          t.gap = idle_cnt;
          inflight.push_back(t);
          idle_cnt = 0;
        end else if (idle_cnt < 15) idle_cnt++;
      end
    endtask
  endclass

  // ==========================================================================
  // 5. Agent
  // ==========================================================================
  class alu8_agent extends uvm_agent;
    `uvm_component_utils(alu8_agent)
    alu8_sequencer sqr;
    alu8_driver    drv;
    alu8_monitor   mon;

    function new(string name, uvm_component parent); super.new(name, parent); endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      mon = alu8_monitor::type_id::create("mon", this);
      if (get_is_active() == UVM_ACTIVE) begin
        sqr = alu8_sequencer::type_id::create("sqr", this);
        drv = alu8_driver::type_id::create("drv", this);
      end
    endfunction

    function void connect_phase(uvm_phase phase);
      if (get_is_active() == UVM_ACTIVE)
        drv.seq_item_port.connect(sqr.seq_item_export);
    endfunction
  endclass

  // ==========================================================================
  // 6. Scoreboard
  // ==========================================================================
  class alu8_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(alu8_scoreboard)
    uvm_analysis_imp #(alu8_item, alu8_scoreboard) imp;
    int unsigned n_checked, n_errors;

    function new(string name, uvm_component parent); super.new(name, parent); endfunction
    function void build_phase(uvm_phase phase); imp = new("imp", this); endfunction

    function void write(alu8_item t);
      alu8_res_t e = alu8_ref(t.op, t.a, t.b);
      n_checked++;
      if ({t.y, t.c, t.z, t.n, t.v, t.err} !== e) begin
        n_errors++;
        `uvm_error("SCB", $sformatf("MISMATCH %s | REF y=%h CZNVE=%b%b%b%b%b",
                   t.convert2string(), e.y, e.c, e.z, e.n, e.v, e.err))
      end
    endfunction

    function void report_phase(uvm_phase phase);
      `uvm_info("SCB", $sformatf("checked=%0d errors=%0d", n_checked, n_errors), UVM_NONE)
    endfunction
  endclass

  // ==========================================================================
  // 7. Coverage collector (uvm_subscriber) - cùng mô hình với bước 6
  // ==========================================================================
  class alu8_coverage extends uvm_subscriber #(alu8_item);
    `uvm_component_utils(alu8_coverage)
    alu8_item t;

    covergroup cg_alu;
      option.per_instance = 1;
      cp_op: coverpoint t.op {
        bins add = {OP_ADD}; bins sub = {OP_SUB}; bins and_ = {OP_AND};
        bins or_ = {OP_OR};  bins xor_ = {OP_XOR}; bins not_ = {OP_NOT};
        bins shl = {OP_SHL}; bins shr = {OP_SHR}; bins sar = {OP_SAR};
        bins rol = {OP_ROL}; bins ror = {OP_ROR}; bins inc = {OP_INC};
        bins dec = {OP_DEC}; bins rsv = {[13:15]};
      }
      cp_a: coverpoint t.a {
        bins zero = {8'h00}; bins one = {8'h01}; bins max_pos = {8'h7F};
        bins min_neg = {8'h80}; bins all_ones = {8'hFF};
        bins pos = {[8'h02:8'h7E]}; bins neg = {[8'h81:8'hFE]};
      }
      cp_b: coverpoint t.b {
        bins zero = {8'h00}; bins one = {8'h01}; bins max_pos = {8'h7F};
        bins min_neg = {8'h80}; bins all_ones = {8'hFF};
        bins pos = {[8'h02:8'h7E]}; bins neg = {[8'h81:8'hFE]};
      }
      cp_c: coverpoint t.c { bins clr = {0}; bins set = {1}; }
      cp_z: coverpoint t.z { bins clr = {0}; bins set = {1}; }
      cp_n: coverpoint t.n { bins clr = {0}; bins set = {1}; }
      cp_v: coverpoint t.v { bins clr = {0}; bins set = {1}; }
      x_op_a: cross cp_op, cp_a { ignore_bins rsv = binsof(cp_op.rsv); }
      x_op_b: cross cp_op, cp_b {
        ignore_bins unary = binsof(cp_op) intersect
          {OP_NOT, OP_SHL, OP_SHR, OP_SAR, OP_ROL, OP_ROR, OP_INC, OP_DEC, [13:15]};
      }
      x_op_c: cross cp_op, cp_c {
        ignore_bins logic_c1 = binsof(cp_op) intersect {OP_AND, OP_OR, OP_XOR, OP_NOT}
                               && binsof(cp_c.set);
        ignore_bins rsv = binsof(cp_op.rsv);
      }
      x_op_z: cross cp_op, cp_z { ignore_bins rsv = binsof(cp_op.rsv); }
      x_op_n: cross cp_op, cp_n {
        ignore_bins shr_n1 = binsof(cp_op.shr) && binsof(cp_n.set);
        ignore_bins rsv    = binsof(cp_op.rsv);
      }
      x_op_v: cross cp_op, cp_v {
        ignore_bins non_arith_v1 = binsof(cp_op) intersect
          {OP_AND, OP_OR, OP_XOR, OP_NOT, OP_SHL, OP_SHR, OP_SAR, OP_ROL, OP_ROR}
          && binsof(cp_v.set);
        ignore_bins rsv = binsof(cp_op.rsv);
      }
      cp_sub_eq: coverpoint (t.a == t.b) iff (t.op == OP_SUB) {
        bins equal = {1}; bins differ = {0};
      }
      cp_gap: coverpoint t.gap { bins b2b = {0}; bins gap1 = {1}; bins gap2_3 = {[2:3]}; }
      cp_op_seq: coverpoint t.op {
        bins add_then_sub   = (OP_ADD => OP_SUB);
        bins arith_to_logic = (OP_ADD, OP_SUB => OP_AND, OP_OR, OP_XOR);
        bins rsv_then_legal = ([13:15] => [0:12]);
      }
    endgroup

    function new(string name, uvm_component parent);
      super.new(name, parent);
      cg_alu = new();
    endfunction

    function void write(alu8_item t);
      this.t = t;
      cg_alu.sample();
    endfunction

    function void report_phase(uvm_phase phase);
      `uvm_info("COV", $sformatf("COVSUM cg_alu %6.2f", cg_alu.get_inst_coverage()), UVM_NONE)
    endfunction
  endclass

  // ==========================================================================
  // 8. Environment
  // ==========================================================================
  class alu8_env extends uvm_env;
    `uvm_component_utils(alu8_env)
    alu8_agent      agt;
    alu8_scoreboard scb;
    alu8_coverage   cov;

    function new(string name, uvm_component parent); super.new(name, parent); endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      agt = alu8_agent::type_id::create("agt", this);
      scb = alu8_scoreboard::type_id::create("scb", this);
      cov = alu8_coverage::type_id::create("cov", this);
    endfunction

    function void connect_phase(uvm_phase phase);
      agt.mon.ap.connect(scb.imp);
      agt.mon.ap.connect(cov.analysis_export);
    endfunction
  endclass

  // ==========================================================================
  // 9. Tests
  // ==========================================================================
  class alu8_test_base extends uvm_test;
    `uvm_component_utils(alu8_test_base)
    alu8_env     env;
    int unsigned n_txn = 1000;

    function new(string name, uvm_component parent); super.new(name, parent); endfunction

    function void build_phase(uvm_phase phase);
      super.build_phase(phase);
      env = alu8_env::type_id::create("env", this);
      void'($value$plusargs("N=%d", n_txn));
    endfunction

    // Lớp con chỉ cần chọn sequence
    virtual function alu8_random_seq make_seq();
      return alu8_random_seq::type_id::create("seq");
    endfunction

    task run_phase(uvm_phase phase);
      alu8_random_seq seq = make_seq();
      seq.n_txn = n_txn;
      phase.raise_objection(this);
      seq.start(env.agt.sqr);
      #100ns;                                  // chờ giao dịch cuối đi qua DUT
      phase.drop_objection(this);
    endtask

    function void report_phase(uvm_phase phase);
      uvm_report_server rs = uvm_report_server::get_server();
      if (rs.get_severity_count(UVM_ERROR) + rs.get_severity_count(UVM_FATAL) == 0 &&
          env.scb.n_checked == n_txn)
        `uvm_info("TEST", "*** TEST PASSED ***", UVM_NONE)
      else
        `uvm_info("TEST", "*** TEST FAILED ***", UVM_NONE)
    endfunction
  endclass

  class alu8_random_test extends alu8_test_base;
    `uvm_component_utils(alu8_random_test)
    function new(string name, uvm_component parent); super.new(name, parent); endfunction
  endclass

  class alu8_corner_test extends alu8_test_base;
    `uvm_component_utils(alu8_corner_test)
    function new(string name, uvm_component parent); super.new(name, parent); endfunction
    virtual function alu8_random_seq make_seq();
      alu8_corner_seq s = alu8_corner_seq::type_id::create("seq");
      return s;
    endfunction
  endclass

endpackage : alu8_uvm_pkg
