# =============================================================================
# Makefile for Async FIFO UVM Verification (Part 6.10 + AGENTS.md Sec. 4)
# Supports Synopsys VCS + Verdi (primary) and Mentor QuestaSim / ModelSim.
# =============================================================================

SIMULATOR  ?= VCS
SEED       ?= random
VERDI_HOME ?= /home/cad/eda/SYNOPSYS/verdi_vX-2025.06/verdi/X-2025.06
export VERDI_HOME

WORK      = work
RTL       = ../rtl/cdc_sync.v ../rtl/w_ptr_handler.v ../rtl/r_ptr_handler.v ../rtl/fifo_mem.v ../rtl/async_fifo.v
IFACES    = ../tb/fifo_wr_if.sv ../tb/fifo_rd_if.sv ../tb/fifo_sva.sv
SV_PKG    = ../test/fifo_test_pkg.sv
SV_TOP    = ../tb/top.sv
INC       = +incdir+../rtl +incdir+../tb +incdir+../test +incdir+../fifo_wr_prod_agt_top +incdir+../fifo_rd_cons_agt_top

# QuestaSim / ModelSim options
VSIMOPT   = -vopt -voptargs=+acc
VSIMCOV   = -coverage -sva

# Test names matching docs/vplan.md Sec. 1.7
T_RST     = fifo_reset_test
T_SMOKE   = fifo_smoke_rw_test
T_FULL    = fifo_full_overflow_test
T_EMPTY   = fifo_empty_underflow_test
T_SIM     = fifo_sim_rw_test
T_WRAP    = fifo_wraparound_test
T_ASYNC   = fifo_async_clocks_test
T_RAND    = fifo_rand_stress_test
T_PARAM   = fifo_param_sweep_test
T_MRST    = fifo_mid_reset_test

help:
	@echo "================================================================================"
	@echo " USAGE: make <target> [SIMULATOR=VCS|Questa]"
	@echo "  clean      : Remove simulation, log, waveform, and coverage outputs"
	@echo "  sv_cmp     : Compile RTL, interfaces, SVA, package, and top.sv"
	@echo "  run_smoke  : Run Gate G3 smoke test (fifo_smoke_rw_test)"
	@echo "  run_test0  : Run $(T_RST)"
	@echo "  run_test1  : Run $(T_FULL)"
	@echo "  run_test2  : Run $(T_EMPTY)"
	@echo "  run_test3  : Run $(T_SIM)"
	@echo "  run_test4  : Run $(T_WRAP)"
	@echo "  run_test5  : Run $(T_ASYNC)"
	@echo "  run_test6  : Run $(T_RAND)"
	@echo "  run_test7  : Run $(T_PARAM) (stretch)"
	@echo "  run_test8  : Run $(T_MRST)  (stretch)"
	@echo "  regress    : Clean, compile, and run minimum regression suite + merge cov"
	@echo "  report     : Generate merged coverage report"
	@echo "  cov        : Open coverage GUI"
	@echo "  view_smoke : Open smoke test waveform"
	@echo "================================================================================"

clean      : clean_$(SIMULATOR)
sv_cmp     : sv_cmp_$(SIMULATOR)
run_smoke  : run_smoke_$(SIMULATOR)
run_test0  : run_test0_$(SIMULATOR)
run_test1  : run_test1_$(SIMULATOR)
run_test2  : run_test2_$(SIMULATOR)
run_test3  : run_test3_$(SIMULATOR)
run_test4  : run_test4_$(SIMULATOR)
run_test5  : run_test5_$(SIMULATOR)
run_test6  : run_test6_$(SIMULATOR)
run_test7  : run_test7_$(SIMULATOR)
run_test8  : run_test8_$(SIMULATOR)
view_smoke : view_smoke_$(SIMULATOR)
regress    : regress_$(SIMULATOR)
report     : report_$(SIMULATOR)
cov        : cov_$(SIMULATOR)

# ----------------------------- QuestaSim / ModelSim Targets -----------------------------#
sv_cmp_Questa:
	vlib $(WORK)
	vmap work $(WORK)
	vlog -sv -timescale 1ns/1ps -work $(WORK) $(RTL) $(INC) $(IFACES) $(SV_PKG) $(SV_TOP)

run_smoke_Questa: sv_cmp_Questa
	mkdir -p logs waves cov
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "log -r /*; coverage save -onexit cov/smoke.ucdb; run -all; exit" -wlf waves/smoke.wlf -l logs/smoke.log -sv_seed $(SEED) work.top +UVM_TESTNAME=$(T_SMOKE) +UVM_VERBOSITY=UVM_LOW

run_test0_Questa:
	mkdir -p logs waves cov
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "coverage save -onexit cov/test0.ucdb; run -all; exit" -wlf waves/test0.wlf -l logs/test0.log -sv_seed $(SEED) work.top +UVM_TESTNAME=$(T_RST)

run_test1_Questa:
	mkdir -p logs waves cov
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "coverage save -onexit cov/test1.ucdb; run -all; exit" -wlf waves/test1.wlf -l logs/test1.log -sv_seed $(SEED) work.top +UVM_TESTNAME=$(T_FULL)

run_test2_Questa:
	mkdir -p logs waves cov
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "coverage save -onexit cov/test2.ucdb; run -all; exit" -wlf waves/test2.wlf -l logs/test2.log -sv_seed $(SEED) work.top +UVM_TESTNAME=$(T_EMPTY)

run_test3_Questa:
	mkdir -p logs waves cov
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "coverage save -onexit cov/test3.ucdb; run -all; exit" -wlf waves/test3.wlf -l logs/test3.log -sv_seed $(SEED) work.top +UVM_TESTNAME=$(T_SIM)

run_test4_Questa:
	mkdir -p logs waves cov
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "coverage save -onexit cov/test4.ucdb; run -all; exit" -wlf waves/test4.wlf -l logs/test4.log -sv_seed $(SEED) work.top +UVM_TESTNAME=$(T_WRAP)

run_test5_Questa:
	mkdir -p logs waves cov
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "coverage save -onexit cov/test5a.ucdb; run -all; exit" -wlf waves/test5a.wlf -l logs/test5a.log -sv_seed $(SEED) work.top +UVM_TESTNAME=$(T_ASYNC) +CLK_MODE=fast_wr
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "coverage save -onexit cov/test5b.ucdb; run -all; exit" -wlf waves/test5b.wlf -l logs/test5b.log -sv_seed $(SEED) work.top +UVM_TESTNAME=$(T_ASYNC) +CLK_MODE=slow_rd
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "coverage save -onexit cov/test5c.ucdb; run -all; exit" -wlf waves/test5c.wlf -l logs/test5c.log -sv_seed $(SEED) work.top +UVM_TESTNAME=$(T_ASYNC) +CLK_MODE=equal

run_test6_Questa:
	mkdir -p logs waves cov
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "coverage save -onexit cov/test6.ucdb; run -all; exit" -wlf waves/test6.wlf -l logs/test6.log -sv_seed $(SEED) work.top +UVM_TESTNAME=$(T_RAND)

run_test7_Questa:
	mkdir -p logs waves cov
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "coverage save -onexit cov/test7.ucdb; run -all; exit" -wlf waves/test7.wlf -l logs/test7.log -sv_seed $(SEED) work.top +UVM_TESTNAME=$(T_PARAM)

run_test8_Questa:
	mkdir -p logs waves cov
	vsim -cvgperinstance $(VSIMOPT) $(VSIMCOV) -c -do "coverage save -onexit cov/test8.ucdb; run -all; exit" -wlf waves/test8.wlf -l logs/test8.log -sv_seed $(SEED) work.top +UVM_TESTNAME=$(T_MRST)

report_Questa:
	vcover merge cov/merged.ucdb cov/smoke.ucdb cov/test0.ucdb cov/test1.ucdb cov/test2.ucdb cov/test3.ucdb cov/test4.ucdb cov/test5a.ucdb cov/test5b.ucdb cov/test5c.ucdb cov/test6.ucdb
	vcover report -cvg -details -nocompactcrossbins -codeAll -assert -directive -html -output covhtmlreport cov/merged.ucdb

regress_Questa: clean_Questa sv_cmp_Questa run_smoke_Questa run_test0_Questa run_test1_Questa run_test2_Questa run_test3_Questa run_test4_Questa run_test5_Questa run_test6_Questa report_Questa

view_smoke_Questa:
	vsim -view waves/smoke.wlf

cov_Questa:
	firefox covhtmlreport/index.html &

clean_Questa:
	rm -rf $(WORK) transcript* logs/* waves/* cov/* covhtmlreport modelsim.ini *.wlf

# ----------------------------- Synopsys VCS + Verdi Targets -----------------------------#
sv_cmp_VCS:
	mkdir -p logs waves cov
	VERDI_HOME=$(VERDI_HOME) vcs -full64 -sverilog -ntb_opts uvm-1.2 -timescale=1ns/1ps -debug_access+all -kdb -lca -cm line+cond+fsm+tgl+branch+assert -l logs/vcs_cmp.log $(RTL) $(INC) $(IFACES) $(SV_PKG) $(SV_TOP)

run_smoke_VCS: sv_cmp_VCS
	./simv -l logs/smoke.log +DUMP_FSDB +fsdbfile+waves/smoke.fsdb -cm line+cond+fsm+tgl+branch+assert -cm_dir ./cov/smoke +ntb_random_seed_automatic +UVM_TESTNAME=$(T_SMOKE) +UVM_VERBOSITY=UVM_LOW

run_test0_VCS:
	./simv -l logs/test0.log +DUMP_FSDB +fsdbfile+waves/test0.fsdb -cm line+cond+fsm+tgl+branch+assert -cm_dir ./cov/test0 +ntb_random_seed_automatic +UVM_TESTNAME=$(T_RST)

run_test1_VCS:
	./simv -l logs/test1.log +DUMP_FSDB +fsdbfile+waves/test1.fsdb -cm line+cond+fsm+tgl+branch+assert -cm_dir ./cov/test1 +ntb_random_seed_automatic +UVM_TESTNAME=$(T_FULL)

run_test2_VCS:
	./simv -l logs/test2.log +DUMP_FSDB +fsdbfile+waves/test2.fsdb -cm line+cond+fsm+tgl+branch+assert -cm_dir ./cov/test2 +ntb_random_seed_automatic +UVM_TESTNAME=$(T_EMPTY)

run_test3_VCS:
	./simv -l logs/test3.log +DUMP_FSDB +fsdbfile+waves/test3.fsdb -cm line+cond+fsm+tgl+branch+assert -cm_dir ./cov/test3 +ntb_random_seed_automatic +UVM_TESTNAME=$(T_SIM)

run_test4_VCS:
	./simv -l logs/test4.log +DUMP_FSDB +fsdbfile+waves/test4.fsdb -cm line+cond+fsm+tgl+branch+assert -cm_dir ./cov/test4 +ntb_random_seed_automatic +UVM_TESTNAME=$(T_WRAP)

run_test5_VCS:
	./simv -l logs/test5a.log +DUMP_FSDB +fsdbfile+waves/test5a.fsdb -cm line+cond+fsm+tgl+branch+assert -cm_dir ./cov/test5a +ntb_random_seed_automatic +UVM_TESTNAME=$(T_ASYNC) +CLK_MODE=fast_wr
	./simv -l logs/test5b.log +DUMP_FSDB +fsdbfile+waves/test5b.fsdb -cm line+cond+fsm+tgl+branch+assert -cm_dir ./cov/test5b +ntb_random_seed_automatic +UVM_TESTNAME=$(T_ASYNC) +CLK_MODE=slow_rd
	./simv -l logs/test5c.log +DUMP_FSDB +fsdbfile+waves/test5c.fsdb -cm line+cond+fsm+tgl+branch+assert -cm_dir ./cov/test5c +ntb_random_seed_automatic +UVM_TESTNAME=$(T_ASYNC) +CLK_MODE=equal

run_test6_VCS:
	./simv -l logs/test6.log +DUMP_FSDB +fsdbfile+waves/test6.fsdb -cm line+cond+fsm+tgl+branch+assert -cm_dir ./cov/test6 +ntb_random_seed_automatic +UVM_TESTNAME=$(T_RAND)

run_test7_VCS:
	./simv -l logs/test7.log +DUMP_FSDB +fsdbfile+waves/test7.fsdb -cm line+cond+fsm+tgl+branch+assert -cm_dir ./cov/test7 +ntb_random_seed_automatic +UVM_TESTNAME=$(T_PARAM)

run_test8_VCS:
	./simv -l logs/test8.log +DUMP_FSDB +fsdbfile+waves/test8.fsdb -cm line+cond+fsm+tgl+branch+assert -cm_dir ./cov/test8 +ntb_random_seed_automatic +UVM_TESTNAME=$(T_MRST)

report_VCS:
	urg -dir cov/smoke.vdb cov/test0.vdb cov/test1.vdb cov/test2.vdb cov/test3.vdb cov/test4.vdb cov/test5a.vdb cov/test5b.vdb cov/test5c.vdb cov/test6.vdb -dbname cov/merged_dir -format both -report urgReport

regress_VCS: clean_VCS sv_cmp_VCS run_smoke_VCS run_test0_VCS run_test1_VCS run_test2_VCS run_test3_VCS run_test4_VCS run_test5_VCS run_test6_VCS report_VCS

view_smoke_VCS:
	verdi -ssf waves/smoke.fsdb &

cov_VCS:
	verdi -cov -covdir cov/merged_dir.vdb &

clean_VCS:
	rm -rf simv* csrc* *.tmp *.vpd *.vdb *.key logs/* waves/* cov/* *hdrs.h urgReport* novas* verdi*
