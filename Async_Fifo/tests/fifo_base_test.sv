//------------------------------------------------------------------------------
// File        : tests/fifo_base_test.sv
// Description : Shared base UVM test building fifo_env, exposing CDC-safe
//               burst/drain helper tasks so individual tests stay concise, and
//               reporting pass/fail from UVM report server counts.
//------------------------------------------------------------------------------
`ifndef FIFO_BASE_TEST_SV
`define FIFO_BASE_TEST_SV

class fifo_base_test extends uvm_test;

    `uvm_component_utils(fifo_base_test)

    localparam int DEPTH = (1 << `FIFO_ADDR_WIDTH);

    fifo_env env;
    realtime w_period_ns = 10.0;
    realtime r_period_ns = 10.0;

    function new(string name = "fifo_base_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = fifo_env::type_id::create("env", this);
        void'(uvm_config_db #(realtime)::get(this, "", "w_period_ns", w_period_ns));
        void'(uvm_config_db #(realtime)::get(this, "", "r_period_ns", r_period_ns));
    endfunction : build_phase

    function void end_of_elaboration_phase(uvm_phase phase);
        super.end_of_elaboration_phase(phase);
        uvm_top.set_timeout(5ms, 1);
        if (uvm_report_enabled(UVM_HIGH)) begin
            uvm_top.print_topology();
        end
    endfunction : end_of_elaboration_phase

    // Waits N cycles of whichever clock domain is slower so 2-FF CDC sync
    // and registered dout outputs settle cleanly across clock ratios.
    task wait_slow_cycles(int unsigned cycles = 6);
        realtime slow_ns;
        slow_ns = (w_period_ns > r_period_ns) ? w_period_ns : r_period_ns;
        #(slow_ns * cycles);
    endtask : wait_slow_cycles

    task run_wr_burst(
        int unsigned                 count,
        fifo_wr_burst_seq::wr_mode_e mode       = fifo_wr_burst_seq::MODE_INCR,
        bit                          force_w_en = 1'b1,
        int unsigned                 min_idle   = 0,
        int unsigned                 max_idle   = 0
    );
        fifo_wr_burst_seq seq;
        seq             = fifo_wr_burst_seq::type_id::create("wr_burst_seq");
        seq.num_writes  = count;
        seq.mode        = mode;
        seq.force_w_en  = force_w_en;
        seq.min_idle    = min_idle;
        seq.max_idle    = max_idle;
        seq.start(env.vsqr.wr_sqr);
    endtask : run_wr_burst

    task run_rd_burst(
        int unsigned count,
        bit          force_r_en = 1'b1,
        int unsigned min_idle   = 0,
        int unsigned max_idle   = 0
    );
        fifo_rd_burst_seq seq;
        seq            = fifo_rd_burst_seq::type_id::create("rd_burst_seq");
        seq.num_reads  = count;
        seq.force_r_en = force_r_en;
        seq.min_idle   = min_idle;
        seq.max_idle   = max_idle;
        seq.start(env.vsqr.rd_sqr);
    endtask : run_rd_burst

    // Drains any items left in the scoreboard's golden queue cleanly at end of
    // test, bounded by a safety iteration limit in case empty sticks high.
    task drain_remaining(int unsigned extra_idle_cycles = 6);
        int unsigned safety_passes = 0;
        wait_slow_cycles(6);
        while ((env.sb.get_occupancy() > 0) && (safety_passes < 8)) begin
            run_rd_burst(env.sb.get_occupancy() + 2, 1'b1, 0, 0);
            wait_slow_cycles(6);
            safety_passes++;
        end
        wait_slow_cycles(extra_idle_cycles);
    endtask : drain_remaining

    function void report_phase(uvm_phase phase);
        uvm_report_server svr;
        int unsigned      err_cnt;
        super.report_phase(phase);

        svr     = uvm_report_server::get_server();
        err_cnt = svr.get_severity_count(UVM_ERROR) + svr.get_severity_count(UVM_FATAL);

        if (err_cnt == 0) begin
            `uvm_info("TEST_RESULT", $sformatf("%s PASSED (0 errors)", get_type_name()), UVM_NONE)
        end else begin
            `uvm_error("TEST_RESULT", $sformatf("%s FAILED (%0d error/fatal)", get_type_name(), err_cnt))
        end
    endfunction : report_phase

endclass : fifo_base_test

`endif // FIFO_BASE_TEST_SV
