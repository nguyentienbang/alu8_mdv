# ============================================================================
# File    : scripts/riviera_edaplayground/run.do  (tùy chọn)
# Mô tả   : Trên EDA Playground, tick "Use run.do Tcl file" rồi dán nội dung
#           này để Riviera-PRO lưu và in thêm báo cáo độ phủ của chính tool.
#           (Cú pháp acdb có thể khác giữa các phiên bản Riviera; nếu lỗi,
#            bỏ 3 dòng acdb/exec - các dòng COVSUM của testbench vẫn in ra.)
# ============================================================================
vsim +access+r tb_alu8_mdv -sv_seed 1 +TEST=corner +N=2000
run -all
acdb save
acdb report -db fcover.acdb -txt -o cov.txt
exec cat cov.txt
exit
