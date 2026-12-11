//------------------------------------------------------------------------------
// File        : tests/fifo_mid_reset_test.sv
// Description : Stretch test for F-10 (W-08, C-12): sequences idle, full-hold,
//               and mid-stream traffic windows so +MID_RESET_NS pulses can hit
//               empty (400ns), full (1850ns), and mid-level (2500ns) states,
//               then verifies clean post-reset transfers with zero stale data.
//------------------------------------------------------------------------------
`ifndef FIFO_MID_RESET_TEST_SV
`define FIFO_MID_RESET_TEST_SV

class fifo_mid_reset_test extends fifo_base_test;

    `uvm_component_utils(fifo_mid_reset_test)

    function new(string name = "fifo_mid_reset_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

    task run_phase(uvm_phase phase);
        fifo_sim_rw_vseq vseq;
        phase.raise_objection(this);

        wait_slow_cycles(8);

        // Phase 0: Small write+drain so wr_accepted_cnt > 0, then idle window
        // (~320ns..520ns) where MID_RESET_NS=400 hits rst_at_empty.
        run_wr_burst(4, fifo_wr_burst_seq::MODE_INCR);
        wait_slow_cycles(5);
        run_rd_burst(4);
        wait_slow_cycles(26);

        // Phase 1: Fill to DEPTH and hold idle (~1800ns..2000ns) where
        // MID_RESET_NS=1850 hits rst_at_full.
        run_wr_burst(DEPTH, fifo_wr_burst_seq::MODE_INCR);
        wait_slow_cycles(20);

        // Phase 2: Mid-stream R/W traffic where MID_RESET_NS=2500 hits rst_at_mid.
        vseq                = fifo_sim_rw_vseq::type_id::create("mid_rst_vseq");
        vseq.prefill_writes = 0;
        vseq.sim_writes     = DEPTH;
        vseq.sim_reads      = DEPTH / 2;
        vseq.wr_mode        = fifo_wr_burst_seq::MODE_RANDOM;
        vseq.start(env.vsqr);
        wait_slow_cycles(15);

        // Phase 3: Fresh post-reset verification burst + clean drain
        run_wr_burst(32, fifo_wr_burst_seq::MODE_INCR);
        wait_slow_cycles(6);
        run_rd_burst(32);
        drain_remaining();

        phase.drop_objection(this);
    endtask : run_phase

endclass : fifo_mid_reset_test

`endif // FIFO_MID_RESET_TEST_SV
