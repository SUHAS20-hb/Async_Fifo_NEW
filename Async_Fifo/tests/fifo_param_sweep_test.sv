//------------------------------------------------------------------------------
// File        : tests/fifo_param_sweep_test.sv
// Description : Stretch test for F-09 (W-07, C-11): exercises full/empty,
//               overflow/underflow blocking, corner data patterns, and pointer
//               wrap-around under compile-time DATA_WIDTH / ADDR_WIDTH sweeps.
//------------------------------------------------------------------------------
`ifndef FIFO_PARAM_SWEEP_TEST_SV
`define FIFO_PARAM_SWEEP_TEST_SV

class fifo_param_sweep_test extends fifo_base_test;

    `uvm_component_utils(fifo_param_sweep_test)

    function new(string name = "fifo_param_sweep_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

    task run_phase(uvm_phase phase);
        fifo_sim_rw_vseq vseq;
        int unsigned     corner_cnt;
        phase.raise_objection(this);

        wait_slow_cycles(8);

        // 1. Fill to DEPTH + overflow check
        run_wr_burst(DEPTH + 4, fifo_wr_burst_seq::MODE_INCR);
        wait_slow_cycles(6);
        run_rd_burst(DEPTH + 4);
        drain_remaining();

        // 2. Corner data patterns scaled to DATA_WIDTH
        corner_cnt = 4 + (2 * `FIFO_DATA_WIDTH) + 16;
        run_wr_burst(corner_cnt, fifo_wr_burst_seq::MODE_CORNERS);
        wait_slow_cycles(6);
        run_rd_burst(corner_cnt);
        drain_remaining();

        // 3. Wrap past 2*DEPTH
        vseq                = fifo_sim_rw_vseq::type_id::create("param_wrap_vseq");
        vseq.prefill_writes = (DEPTH / 2);
        vseq.sim_writes     = (2 * DEPTH) + 16;
        vseq.sim_reads      = (2 * DEPTH) + 16;
        vseq.wr_mode        = fifo_wr_burst_seq::MODE_RANDOM;
        vseq.start(env.vsqr);
        drain_remaining();

        phase.drop_objection(this);
    endtask : run_phase

endclass : fifo_param_sweep_test

`endif // FIFO_PARAM_SWEEP_TEST_SV
