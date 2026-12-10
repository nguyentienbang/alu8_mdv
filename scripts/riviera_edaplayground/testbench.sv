// ============================================================================
// File    : scripts/riviera_edaplayground/testbench.sv
// Mô tả   : Dán vào ô "testbench.sv" trên EDA Playground.
//           Thêm các tab: alu8_ref_pkg.sv, alu8_if.sv, alu8_sva.sv,
//           alu8_tb_pkg.sv, tb_alu8_mdv.sv (copy từ tb/common và tb/03_mdv).
//  Cài đặt bên trái màn hình:
//     Testbench + Design : SystemVerilog/Verilog
//     UVM / OVM          : None   (chọn UVM 1.2 nếu chạy bước 11)
//     Tools & Simulators : Aldec Riviera Pro
//     Compile Options    : -timescale 1ns/1ps
//     Run Options        : +access+r +TEST=corner +N=2000
//  Bấm Run, kết quả độ phủ in ở cuối log (các dòng COVSUM).
// ============================================================================
// (EDA Playground biên dịch design.sv TRƯỚC testbench.sv, nên package
//  alu8_defs_pkg đã có sẵn khi tới đây.)
`include "alu8_ref_pkg.sv"
`include "alu8_if.sv"
`include "alu8_sva.sv"
`include "alu8_tb_pkg.sv"
`include "tb_alu8_mdv.sv"
