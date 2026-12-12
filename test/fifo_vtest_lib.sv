// =============================================================================
// File    : fifo_vtest_lib.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Base test and scenario tests mapping 1-to-1 to docs/vplan.md Sec 1.7.
// =============================================================================

class fifo_base_test extends uvm_test;

    `uvm_component_utils(fifo_base_test)

    //--------------------------------------------------------------------------
    // Handles & config objects
    //--------------------------------------------------------------------------
    fifo_tb                   envh;
    fifo_env_config           m_cfg;
    fifo_wr_prod_agent_config m_wr_cfg[];
    fifo_rd_cons_agent_config m_rd_cfg[];
    int                       no_of_duts = `FIFO_DFLT_NO_OF_DUTS;

    //--------------------------------------------------------------------------
    // Extern method prototypes
    //--------------------------------------------------------------------------
    extern function new(string name = "fifo_base_test", uvm_component parent = null);
    extern function void config_fifo();
    extern function void build_phase(uvm_phase phase);
    extern function void end_of_elaboration_phase(uvm_phase phase);
    extern task run_vseq(uvm_phase phase, uvm_sequence vseq);
    extern function void report_phase(uvm_phase phase);

endclass : fifo_base_test

//----------------- new method -------------------//
function fifo_base_test::new(string name = "fifo_base_test", uvm_component parent = null);
    super.new(name, parent);
endfunction : new

//----------------- config_fifo method -------------------//
function void fifo_base_test::config_fifo();
    string clk_mode_str;

    m_wr_cfg = new[no_of_duts];
    m_rd_cfg = new[no_of_duts];
    m_cfg.m_wr_cfg = new[no_of_duts];
    m_cfg.m_rd_cfg = new[no_of_duts];

    for (int i = 0; i < no_of_duts; i++) begin
        m_wr_cfg[i] = fifo_wr_prod_agent_config::type_id::create($sformatf("m_wr_cfg[%0d]", i));
        m_wr_cfg[i].is_active = UVM_ACTIVE;
        if (!uvm_config_db#(virtual fifo_wr_if)::get(this, "", $sformatf("fifo_wr_vif_%0d", i), m_wr_cfg[i].vif)) begin
            `uvm_fatal("FIFO_BASE_TEST", "cannot get() m_cfg from uvm_config_db. Have you set() it?")
        end
        m_cfg.m_wr_cfg[i] = m_wr_cfg[i];

        m_rd_cfg[i] = fifo_rd_cons_agent_config::type_id::create($sformatf("m_rd_cfg[%0d]", i));
        m_rd_cfg[i].is_active = UVM_ACTIVE;
        if (!uvm_config_db#(virtual fifo_rd_if)::get(this, "", $sformatf("fifo_rd_vif_%0d", i), m_rd_cfg[i].vif)) begin
            `uvm_fatal("FIFO_BASE_TEST", "cannot get() m_cfg from uvm_config_db. Have you set() it?")
        end
        m_cfg.m_rd_cfg[i] = m_rd_cfg[i];
    end

    m_cfg.no_of_duts              = no_of_duts;
    m_cfg.has_fifo_wr_prod_agent  = 1'b1;
    m_cfg.has_fifo_rd_cons_agent  = 1'b1;
    m_cfg.has_scoreboard          = 1'b1;
    m_cfg.has_virtual_sequencer   = 1'b1;
    m_cfg.has_functional_coverage = 1'b1;

    // Mirror +CLK_MODE plusarg from top.sv into env config for coverage C-09.
    m_cfg.clk_regime = CLK_FAST_WR_SLOW_RD;
    if ($value$plusargs("CLK_MODE=%s", clk_mode_str)) begin
        if (clk_mode_str == "slow_rd") begin
            m_cfg.clk_regime = CLK_SLOW_WR_FAST_RD;
        end else if (clk_mode_str == "equal") begin
            m_cfg.clk_regime = CLK_EQUAL_SKEW;
        end
    end

    uvm_config_db#(fifo_env_config)::set(this, "*", "fifo_env_config", m_cfg);
endfunction : config_fifo

//----------------- build_phase method -------------------//
function void fifo_base_test::build_phase(uvm_phase phase);
    super.build_phase(phase);
    m_cfg = fifo_env_config::type_id::create("m_cfg");
    config_fifo();
    envh = fifo_tb::type_id::create("envh", this);
endfunction : build_phase

//----------------- end_of_elaboration_phase method -------------------//
function void fifo_base_test::end_of_elaboration_phase(uvm_phase phase);
    super.end_of_elaboration_phase(phase);
    uvm_top.print_topology();
    uvm_top.set_timeout(`FIFO_TIMEOUT_NS, 1);
endfunction : end_of_elaboration_phase

//----------------- run_vseq helper -------------------//
task fifo_base_test::run_vseq(uvm_phase phase, uvm_sequence vseq);
    phase.raise_objection(this);
    phase.phase_done.set_drain_time(this, 200ns);
    vseq.start(envh.vseqrh);
    phase.drop_objection(this);
endtask : run_vseq

//----------------- report_phase method -------------------//
function void fifo_base_test::report_phase(uvm_phase phase);
    uvm_report_server svr;
    int err_total;
    super.report_phase(phase);
    svr       = uvm_report_server::get_server();
    err_total = svr.get_severity_count(UVM_ERROR) + svr.get_severity_count(UVM_FATAL);
    if (err_total == 0) begin
        `uvm_info("TEST_RESULT", $sformatf("%s PASSED (0 errors)", get_type_name()), UVM_LOW)
    end else begin
        `uvm_error("TEST_RESULT", $sformatf("%s FAILED (%0d errors)", get_type_name(), err_total))
    end
endfunction : report_phase

// =============================================================================
// Scenario Tests (matching docs/vplan.md Sec 1.7)
// =============================================================================
class fifo_reset_test extends fifo_base_test;
    `uvm_component_utils(fifo_reset_test)
    extern function new(string name = "fifo_reset_test", uvm_component parent = null);
    extern task run_phase(uvm_phase phase);
endclass : fifo_reset_test

function fifo_reset_test::new(string name = "fifo_reset_test", uvm_component parent = null);
    super.new(name, parent);
endfunction : new

task fifo_reset_test::run_phase(uvm_phase phase);
    fifo_reset_vseq vseq = fifo_reset_vseq::type_id::create("vseq");
    run_vseq(phase, vseq);
endtask : run_phase

//------------------------------------------------------------------------------
class fifo_smoke_rw_test extends fifo_base_test;
    `uvm_component_utils(fifo_smoke_rw_test)
    extern function new(string name = "fifo_smoke_rw_test", uvm_component parent = null);
    extern task run_phase(uvm_phase phase);
endclass : fifo_smoke_rw_test

function fifo_smoke_rw_test::new(string name = "fifo_smoke_rw_test", uvm_component parent = null);
    super.new(name, parent);
endfunction : new

task fifo_smoke_rw_test::run_phase(uvm_phase phase);
    fifo_smoke_rw_vseq vseq = fifo_smoke_rw_vseq::type_id::create("vseq");
    run_vseq(phase, vseq);
endtask : run_phase

//------------------------------------------------------------------------------
class fifo_full_overflow_test extends fifo_base_test;
    `uvm_component_utils(fifo_full_overflow_test)
    extern function new(string name = "fifo_full_overflow_test", uvm_component parent = null);
    extern task run_phase(uvm_phase phase);
endclass : fifo_full_overflow_test

function fifo_full_overflow_test::new(string name = "fifo_full_overflow_test", uvm_component parent = null);
    super.new(name, parent);
endfunction : new

task fifo_full_overflow_test::run_phase(uvm_phase phase);
    fifo_full_overflow_vseq vseq = fifo_full_overflow_vseq::type_id::create("vseq");
    run_vseq(phase, vseq);
endtask : run_phase

//------------------------------------------------------------------------------
class fifo_empty_underflow_test extends fifo_base_test;
    `uvm_component_utils(fifo_empty_underflow_test)
    extern function new(string name = "fifo_empty_underflow_test", uvm_component parent = null);
    extern task run_phase(uvm_phase phase);
endclass : fifo_empty_underflow_test

function fifo_empty_underflow_test::new(string name = "fifo_empty_underflow_test", uvm_component parent = null);
    super.new(name, parent);
endfunction : new

task fifo_empty_underflow_test::run_phase(uvm_phase phase);
    fifo_empty_underflow_vseq vseq = fifo_empty_underflow_vseq::type_id::create("vseq");
    run_vseq(phase, vseq);
endtask : run_phase

//------------------------------------------------------------------------------
class fifo_sim_rw_test extends fifo_base_test;
    `uvm_component_utils(fifo_sim_rw_test)
    extern function new(string name = "fifo_sim_rw_test", uvm_component parent = null);
    extern task run_phase(uvm_phase phase);
endclass : fifo_sim_rw_test

function fifo_sim_rw_test::new(string name = "fifo_sim_rw_test", uvm_component parent = null);
    super.new(name, parent);
endfunction : new

task fifo_sim_rw_test::run_phase(uvm_phase phase);
    fifo_sim_rw_vseq vseq = fifo_sim_rw_vseq::type_id::create("vseq");
    run_vseq(phase, vseq);
endtask : run_phase

//------------------------------------------------------------------------------
class fifo_wraparound_test extends fifo_base_test;
    `uvm_component_utils(fifo_wraparound_test)
    extern function new(string name = "fifo_wraparound_test", uvm_component parent = null);
    extern task run_phase(uvm_phase phase);
endclass : fifo_wraparound_test

function fifo_wraparound_test::new(string name = "fifo_wraparound_test", uvm_component parent = null);
    super.new(name, parent);
endfunction : new

task fifo_wraparound_test::run_phase(uvm_phase phase);
    fifo_wraparound_vseq vseq = fifo_wraparound_vseq::type_id::create("vseq");
    run_vseq(phase, vseq);
endtask : run_phase

//------------------------------------------------------------------------------
class fifo_async_clocks_test extends fifo_base_test;
    `uvm_component_utils(fifo_async_clocks_test)
    extern function new(string name = "fifo_async_clocks_test", uvm_component parent = null);
    extern task run_phase(uvm_phase phase);
endclass : fifo_async_clocks_test

function fifo_async_clocks_test::new(string name = "fifo_async_clocks_test", uvm_component parent = null);
    super.new(name, parent);
endfunction : new

task fifo_async_clocks_test::run_phase(uvm_phase phase);
    fifo_async_clocks_vseq vseq = fifo_async_clocks_vseq::type_id::create("vseq");
    run_vseq(phase, vseq);
endtask : run_phase

//------------------------------------------------------------------------------
class fifo_rand_stress_test extends fifo_base_test;
    `uvm_component_utils(fifo_rand_stress_test)
    extern function new(string name = "fifo_rand_stress_test", uvm_component parent = null);
    extern task run_phase(uvm_phase phase);
endclass : fifo_rand_stress_test

function fifo_rand_stress_test::new(string name = "fifo_rand_stress_test", uvm_component parent = null);
    super.new(name, parent);
endfunction : new

task fifo_rand_stress_test::run_phase(uvm_phase phase);
    fifo_rand_stress_vseq vseq = fifo_rand_stress_vseq::type_id::create("vseq");
    run_vseq(phase, vseq);
endtask : run_phase

//------------------------------------------------------------------------------
class fifo_param_sweep_test extends fifo_base_test;
    `uvm_component_utils(fifo_param_sweep_test)
    extern function new(string name = "fifo_param_sweep_test", uvm_component parent = null);
    extern task run_phase(uvm_phase phase);
endclass : fifo_param_sweep_test

function fifo_param_sweep_test::new(string name = "fifo_param_sweep_test", uvm_component parent = null);
    super.new(name, parent);
endfunction : new

task fifo_param_sweep_test::run_phase(uvm_phase phase);
    fifo_param_sweep_vseq vseq = fifo_param_sweep_vseq::type_id::create("vseq");
    run_vseq(phase, vseq);
endtask : run_phase

//------------------------------------------------------------------------------
class fifo_mid_reset_test extends fifo_base_test;
    `uvm_component_utils(fifo_mid_reset_test)
    extern function new(string name = "fifo_mid_reset_test", uvm_component parent = null);
    extern task run_phase(uvm_phase phase);
endclass : fifo_mid_reset_test

function fifo_mid_reset_test::new(string name = "fifo_mid_reset_test", uvm_component parent = null);
    super.new(name, parent);
endfunction : new

task fifo_mid_reset_test::run_phase(uvm_phase phase);
    fifo_mid_reset_vseq vseq = fifo_mid_reset_vseq::type_id::create("vseq");
    run_vseq(phase, vseq);
endtask : run_phase
