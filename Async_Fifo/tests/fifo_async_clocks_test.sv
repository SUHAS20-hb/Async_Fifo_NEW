//------------------------------------------------------------------------------
// File        : tests/fifo_async_clocks_test.sv
// Description : Test for F-06 (W-06, C-04, C-08, A-09): exercises simultaneous
//               reads and writes across near-empty, mid, and near-full levels.
//               Run across clock-ratio plusargs (+W_PERIOD_NS / +R_PERIOD_NS).
//------------------------------------------------------------------------------
`ifndef FIFO_ASYNC_CLOCKS_TEST_SV
`define FIFO_ASYNC_CLOCKS_TEST_SV

class fifo_async_clocks_test extends fifo_base_test;

    `uvm_component_utils(fifo_async_clocks_test)

    function new(string name = "fifo_async_clocks_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

    protected task run_sim_phase(
        string       tag,
        int unsigned prefill,
        int unsigned wr_cnt,
        int unsigned rd_cnt
    );
        fifo_sim_rw_vseq vseq;
        vseq                = fifo_sim_rw_vseq::type_id::create(tag);
        vseq.prefill_writes = prefill;
        vseq.sim_writes     = wr_cnt;
        vseq.sim_reads      = rd_cnt;
        vseq.wr_mode        = fifo_wr_burst_seq::MODE_RANDOM;
        vseq.force_w_en     = 1'b1;
        vseq.force_r_en     = 1'b1;
        vseq.start(env.vsqr);
        drain_remaining(4);
    endtask : run_sim_phase

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        wait_slow_cycles(8);

        // 1. Near-empty simultaneous R/W
        run_sim_phase("near_empty_vseq", 2, 48, 48);
        // 2. Mid-occupancy simultaneous R/W
        run_sim_phase("mid_occ_vseq", (DEPTH / 2), 96, 96);
        // 3. Near-full simultaneous R/W
        run_sim_phase("near_full_vseq", (DEPTH - 3), 96, 96);

        phase.drop_objection(this);
    endtask : run_phase

endclass : fifo_async_clocks_test

`endif // FIFO_ASYNC_CLOCKS_TEST_SV
