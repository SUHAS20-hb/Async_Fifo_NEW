# Makefile for Async FIFO UVM Verification Testbench
# Run from the sim/ directory:  cd sim && make <target>
#
# SIMULATOR = Questa for Siemens/Mentor QuestaSim
# SIMULATOR = VCS    for Synopsys VCS + Verdi

SIMULATOR = VCS

FSDB_PATH = /home/cad/eda/SYNOPSYS/verdi_vX-2025.06/verdi/X-2025.06/share/PLI/VCS/LINUX64
export VERDI_HOME ?= /home/cad/eda/SYNOPSYS/verdi_vX-2025.06/verdi/X-2025.06

# Paths relative to sim/
RTL  = ../rtl/Async_fifo_rtl.sv
INC  = +incdir+../tb +incdir+../tests
SVIF = ../tb/fifo_wr_if.sv ../tb/fifo_rd_if.sv ../tb/fifo_sva.sv
SVPK = ../tb/fifo_tb_pkg.sv ../tests/fifo_test_pkg.sv
SVTB = ../tb/tb_top.sv
ALL_SRC = $(RTL) $(SVIF) $(SVPK) $(SVTB)

work = work
TEST ?= fifo_smoke_rw_test

# Questa options
VSIMOPT    = -vopt -voptargs=+acc
VSIMCOV    = -coverage -sva
VSIMBATCH  = -c -do "log -r /*; coverage save -onexit $(COV_OUT); run -all; exit"

# VCS options (Verdi 2024.09+ uses -debug_access+all -kdb + VERDI_HOME; legacy -P novas.tab/pli.a removed)
VCS_CM     = -cm line+cond+fsm+tgl+branch+assert
VCS_FLAGS  = -l vcs.log -timescale=1ns/1ps -sverilog -ntb_opts uvm-1.2 +define+VCS_FSDB \
             -debug_access+all -full64 -kdb -lca $(VCS_CM)

help:
	@echo "============================================================================================================="
	@echo "! USAGE (run inside sim/):  make <target> [SIMULATOR=VCS|Questa]                                            !"
	@echo "! clean         => Clean logs, coverage DBs, waveforms, and intermediate compile files.                     !"
	@echo "! sv_cmp        => Compile rtl/, tb/, and tests/ in dependency order.                                       !"
	@echo "! run_one       => Clean, compile, and run TEST=<uvm_test_name> (default: fifo_smoke_rw_test).              !"
	@echo "! run_test      => F-02: Smoke R/W test        (fifo_smoke_rw_test)         -> wave1 / mem_cov1             !"
	@echo "! run_test1     => F-01: Reset & idle test     (fifo_reset_test)            -> wave2 / mem_cov2             !"
	@echo "! run_test2     => F-03: Full & overflow test  (fifo_full_overflow_test)    -> wave3 / mem_cov3             !"
	@echo "! run_test3     => F-04: Empty & underflow     (fifo_empty_underflow_test)  -> wave4 / mem_cov4             !"
	@echo "! run_test4     => F-05: Pointer wrap-around   (fifo_wraparound_test)       -> wave5 / mem_cov5             !"
	@echo "! run_test5     => F-06: Async fast-W/slow-R   (10ns vs 35ns)               -> wave6 / mem_cov6             !"
	@echo "! run_test6     => F-06: Async ~equal + skew   (10ns vs 11ns, phase 3ns)    -> wave7 / mem_cov7             !"
	@echo "! run_test7     => F-06: Async slow-W/fast-R   (35ns vs 10ns)               -> wave8 / mem_cov8             !"
	@echo "! run_test8     => F-07: Data corner patterns  (fifo_data_patterns_test)    -> wave9 / mem_cov9             !"
	@echo "! run_test9     => F-08: Random stress test    (fifo_random_stress_test)    -> wave10 / mem_cov10           !"
	@echo "! regress       => Clean, compile once, run all 10 minimum-scope runs, and merge coverage report.           !"
	@echo "! stretch       => Run F-09 (16x16 & 32x8 parameter sweeps) and F-10 (mid-operation reset tests).           !"
	@echo "! report        => Merge coverage databases (mem_cov1..mem_cov10) into HTML/text report.                    !"
	@echo "! cov           => Open merged coverage report (Verdi / Firefox).                                           !"
	@echo "! view_wave1..4 => Open waveform viewer for wave1..wave4.                                                   !"
	@echo "============================================================================================================="

clean: clean_$(SIMULATOR)
sv_cmp: sv_cmp_$(SIMULATOR)
run_one: run_one_$(SIMULATOR)
run_test: run_test_$(SIMULATOR)
run_test1: run_test1_$(SIMULATOR)
run_test2: run_test2_$(SIMULATOR)
run_test3: run_test3_$(SIMULATOR)
run_test4: run_test4_$(SIMULATOR)
run_test5: run_test5_$(SIMULATOR)
run_test6: run_test6_$(SIMULATOR)
run_test7: run_test7_$(SIMULATOR)
run_test8: run_test8_$(SIMULATOR)
run_test9: run_test9_$(SIMULATOR)
view_wave1: view_wave1_$(SIMULATOR)
view_wave2: view_wave2_$(SIMULATOR)
view_wave3: view_wave3_$(SIMULATOR)
view_wave4: view_wave4_$(SIMULATOR)
regress: regress_$(SIMULATOR)
stretch: stretch_$(SIMULATOR)
report: report_$(SIMULATOR)
cov: cov_$(SIMULATOR)

# ----------------------------- Start of Definitions for Siemens/Mentor Questa -------------------------------#

sv_cmp_Questa:
	vlib $(work)
	vmap work $(work)
	vlog -sv -work $(work) -timescale 1ns/1ps $(INC) $(ALL_SRC)

run_one_Questa: clean_Questa sv_cmp_Questa
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov_one; run -all; exit" -wlf wave_one.wlf -l $(TEST).log -sv_seed random work.tb_top +UVM_TESTNAME=$(TEST) +UVM_VERBOSITY=UVM_MEDIUM

run_test_Questa: clean_Questa sv_cmp_Questa run_only_test_Questa
run_only_test_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov1; run -all; exit" -wlf wave_file1.wlf -l test1_smoke.log -sv_seed random work.tb_top +UVM_TESTNAME=fifo_smoke_rw_test
	vcover report -cvg -details -nocompactcrossbins -codeAll -assert -directive -html mem_cov1

run_test1_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov2; run -all; exit" -wlf wave_file2.wlf -l test2_reset.log -sv_seed random work.tb_top +UVM_TESTNAME=fifo_reset_test

run_test2_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov3; run -all; exit" -wlf wave_file3.wlf -l test3_full.log -sv_seed random work.tb_top +UVM_TESTNAME=fifo_full_overflow_test

run_test3_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov4; run -all; exit" -wlf wave_file4.wlf -l test4_empty.log -sv_seed random work.tb_top +UVM_TESTNAME=fifo_empty_underflow_test

run_test4_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov5; run -all; exit" -wlf wave_file5.wlf -l test5_wrap.log -sv_seed random work.tb_top +UVM_TESTNAME=fifo_wraparound_test

run_test5_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov6; run -all; exit" -wlf wave_file6.wlf -l test6_async_fw.log -sv_seed random work.tb_top +UVM_TESTNAME=fifo_async_clocks_test +W_PERIOD_NS=10.0 +R_PERIOD_NS=35.0

run_test6_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov7; run -all; exit" -wlf wave_file7.wlf -l test7_async_eq.log -sv_seed random work.tb_top +UVM_TESTNAME=fifo_async_clocks_test +W_PERIOD_NS=10.0 +R_PERIOD_NS=11.0 +R_PHASE_NS=3.0

run_test7_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov8; run -all; exit" -wlf wave_file8.wlf -l test8_async_sw.log -sv_seed random work.tb_top +UVM_TESTNAME=fifo_async_clocks_test +W_PERIOD_NS=35.0 +R_PERIOD_NS=10.0

run_test8_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov9; run -all; exit" -wlf wave_file9.wlf -l test9_patterns.log -sv_seed random work.tb_top +UVM_TESTNAME=fifo_data_patterns_test

run_test9_Questa:
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit mem_cov10; run -all; exit" -wlf wave_file10.wlf -l test10_random.log -sv_seed random work.tb_top +UVM_TESTNAME=fifo_random_stress_test

stretch_Questa:
	vlib $(work) && vmap work $(work)
	vlog -sv -work $(work) -timescale 1ns/1ps +define+FIFO_DATA_WIDTH=16 +define+FIFO_ADDR_WIDTH=4 $(INC) $(ALL_SRC)
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "coverage save -onexit mem_cov_16x16; run -all; exit" -l stretch_16x16.log -sv_seed random work.tb_top +UVM_TESTNAME=fifo_param_sweep_test +W_PERIOD_NS=10.0 +R_PERIOD_NS=13.0 +R_PHASE_NS=2.0
	vlog -sv -work $(work) -timescale 1ns/1ps +define+FIFO_DATA_WIDTH=32 +define+FIFO_ADDR_WIDTH=3 $(INC) $(ALL_SRC)
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "coverage save -onexit mem_cov_32x8; run -all; exit" -l stretch_32x8.log -sv_seed random work.tb_top +UVM_TESTNAME=fifo_param_sweep_test +W_PERIOD_NS=13.0 +R_PERIOD_NS=10.0 +R_PHASE_NS=1.0
	vlog -sv -work $(work) -timescale 1ns/1ps $(INC) $(ALL_SRC)
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "coverage save -onexit mem_cov_rst_e; run -all; exit" -l stretch_mid_rst_empty.log work.tb_top +UVM_TESTNAME=fifo_mid_reset_test +MID_RESET_NS=400
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "coverage save -onexit mem_cov_rst_f; run -all; exit" -l stretch_mid_rst_full.log work.tb_top +UVM_TESTNAME=fifo_mid_reset_test +MID_RESET_NS=1850
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "coverage save -onexit mem_cov_rst_m; run -all; exit" -l stretch_mid_rst_mid.log work.tb_top +UVM_TESTNAME=fifo_mid_reset_test +MID_RESET_NS=2500

view_wave1_Questa:
	vsim -view wave_file1.wlf
view_wave2_Questa:
	vsim -view wave_file2.wlf
view_wave3_Questa:
	vsim -view wave_file3.wlf
view_wave4_Questa:
	vsim -view wave_file4.wlf

report_Questa:
	vcover merge mem_cov mem_cov1 mem_cov2 mem_cov3 mem_cov4 mem_cov5 mem_cov6 mem_cov7 mem_cov8 mem_cov9 mem_cov10
	vcover report -cvg -details -nocompactcrossbins -codeAll -assert -directive -html mem_cov

regress_Questa: clean_Questa sv_cmp_Questa run_only_test_Questa run_test1_Questa run_test2_Questa run_test3_Questa run_test4_Questa run_test5_Questa run_test6_Questa run_test7_Questa run_test8_Questa run_test9_Questa report_Questa

cov_Questa:
	firefox covhtmlreport/index.html &

clean_Questa:
	rm -rf transcript* *log* fcover* covhtml* mem_cov* *.wlf modelsim.ini work

# ----------------------------- Start of Definitions for Synopsys VCS ----------------------------------------#

sv_cmp_VCS:
	vcs $(VCS_FLAGS) $(INC) $(ALL_SRC)

run_one_VCS: clean_VCS sv_cmp_VCS
	./simv -l $(TEST).log +DUMP_FSDB +fsdbfile+wave_one.fsdb $(VCS_CM) -cm_dir ./mem_cov_one +ntb_random_seed_automatic +UVM_TESTNAME=$(TEST) +UVM_VERBOSITY=UVM_MEDIUM

run_test_VCS: clean_VCS sv_cmp_VCS run_only_test_VCS
run_only_test_VCS:
	./simv -l test1_smoke.log +DUMP_FSDB +fsdbfile+wave1.fsdb $(VCS_CM) -cm_dir ./mem_cov1 +ntb_random_seed_automatic +UVM_TESTNAME=fifo_smoke_rw_test
	urg -dir mem_cov1.vdb -format both -report urgReport1

run_test1_VCS:
	./simv -l test2_reset.log +DUMP_FSDB +fsdbfile+wave2.fsdb $(VCS_CM) -cm_dir ./mem_cov2 +ntb_random_seed_automatic +UVM_TESTNAME=fifo_reset_test

run_test2_VCS:
	./simv -l test3_full.log +DUMP_FSDB +fsdbfile+wave3.fsdb $(VCS_CM) -cm_dir ./mem_cov3 +ntb_random_seed_automatic +UVM_TESTNAME=fifo_full_overflow_test

run_test3_VCS:
	./simv -l test4_empty.log +DUMP_FSDB +fsdbfile+wave4.fsdb $(VCS_CM) -cm_dir ./mem_cov4 +ntb_random_seed_automatic +UVM_TESTNAME=fifo_empty_underflow_test

run_test4_VCS:
	./simv -l test5_wrap.log +DUMP_FSDB +fsdbfile+wave5.fsdb $(VCS_CM) -cm_dir ./mem_cov5 +ntb_random_seed_automatic +UVM_TESTNAME=fifo_wraparound_test

run_test5_VCS:
	./simv -l test6_async_fw.log +DUMP_FSDB +fsdbfile+wave6.fsdb $(VCS_CM) -cm_dir ./mem_cov6 +ntb_random_seed_automatic +UVM_TESTNAME=fifo_async_clocks_test +W_PERIOD_NS=10.0 +R_PERIOD_NS=35.0

run_test6_VCS:
	./simv -l test7_async_eq.log +DUMP_FSDB +fsdbfile+wave7.fsdb $(VCS_CM) -cm_dir ./mem_cov7 +ntb_random_seed_automatic +UVM_TESTNAME=fifo_async_clocks_test +W_PERIOD_NS=10.0 +R_PERIOD_NS=11.0 +R_PHASE_NS=3.0

run_test7_VCS:
	./simv -l test8_async_sw.log +DUMP_FSDB +fsdbfile+wave8.fsdb $(VCS_CM) -cm_dir ./mem_cov8 +ntb_random_seed_automatic +UVM_TESTNAME=fifo_async_clocks_test +W_PERIOD_NS=35.0 +R_PERIOD_NS=10.0

run_test8_VCS:
	./simv -l test9_patterns.log +DUMP_FSDB +fsdbfile+wave9.fsdb $(VCS_CM) -cm_dir ./mem_cov9 +ntb_random_seed_automatic +UVM_TESTNAME=fifo_data_patterns_test

run_test9_VCS:
	./simv -l test10_random.log +DUMP_FSDB +fsdbfile+wave10.fsdb $(VCS_CM) -cm_dir ./mem_cov10 +ntb_random_seed_automatic +UVM_TESTNAME=fifo_random_stress_test

stretch_VCS:
	vcs $(VCS_FLAGS) +define+FIFO_DATA_WIDTH=16 +define+FIFO_ADDR_WIDTH=4 $(INC) $(ALL_SRC)
	./simv -l stretch_16x16.log +DUMP_FSDB +fsdbfile+wave_16x16.fsdb $(VCS_CM) -cm_dir ./mem_cov_16x16 +ntb_random_seed_automatic +UVM_TESTNAME=fifo_param_sweep_test +W_PERIOD_NS=10.0 +R_PERIOD_NS=13.0 +R_PHASE_NS=2.0
	vcs $(VCS_FLAGS) +define+FIFO_DATA_WIDTH=32 +define+FIFO_ADDR_WIDTH=3 $(INC) $(ALL_SRC)
	./simv -l stretch_32x8.log +DUMP_FSDB +fsdbfile+wave_32x8.fsdb $(VCS_CM) -cm_dir ./mem_cov_32x8 +ntb_random_seed_automatic +UVM_TESTNAME=fifo_param_sweep_test +W_PERIOD_NS=13.0 +R_PERIOD_NS=10.0 +R_PHASE_NS=1.0
	vcs $(VCS_FLAGS) $(INC) $(ALL_SRC)
	./simv -l stretch_mid_rst_empty.log +DUMP_FSDB +fsdbfile+wave_rst_e.fsdb $(VCS_CM) -cm_dir ./mem_cov_rst_e +ntb_random_seed_automatic +UVM_TESTNAME=fifo_mid_reset_test +MID_RESET_NS=400
	./simv -l stretch_mid_rst_full.log +DUMP_FSDB +fsdbfile+wave_rst_f.fsdb $(VCS_CM) -cm_dir ./mem_cov_rst_f +ntb_random_seed_automatic +UVM_TESTNAME=fifo_mid_reset_test +MID_RESET_NS=1850
	./simv -l stretch_mid_rst_mid.log +DUMP_FSDB +fsdbfile+wave_rst_m.fsdb $(VCS_CM) -cm_dir ./mem_cov_rst_m +ntb_random_seed_automatic +UVM_TESTNAME=fifo_mid_reset_test +MID_RESET_NS=2500

view_wave1_VCS:
	verdi -ssf wave1.fsdb
view_wave2_VCS:
	verdi -ssf wave2.fsdb
view_wave3_VCS:
	verdi -ssf wave3.fsdb
view_wave4_VCS:
	verdi -ssf wave4.fsdb

report_VCS:
	urg -dir mem_cov1.vdb mem_cov2.vdb mem_cov3.vdb mem_cov4.vdb mem_cov5.vdb mem_cov6.vdb mem_cov7.vdb mem_cov8.vdb mem_cov9.vdb mem_cov10.vdb -dbname merged_dir -format both -report urgReport

regress_VCS: clean_VCS sv_cmp_VCS run_only_test_VCS run_test1_VCS run_test2_VCS run_test3_VCS run_test4_VCS run_test5_VCS run_test6_VCS run_test7_VCS run_test8_VCS run_test9_VCS report_VCS

cov_VCS:
	verdi -cov -covdir merged_dir.vdb

clean_VCS:
	rm -rf simv* csrc* *.tmp *.vpd *.vdb *.key *.log *hdrs.h urgReport* *.fsdb novas* verdi* mem_cov* merged_dir*
