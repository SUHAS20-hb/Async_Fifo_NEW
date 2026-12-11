//------------------------------------------------------------------------------
// File        : tests/fifo_random_stress_test.sv
// Description : Constrained-random stress test for F-08 (C-02..C-10, A-06):
//               drives randomized w_en/r_en, idle gaps, and payloads across
//               multiple pointer wraps, then drains remaining items cleanly.
//------------------------------------------------------------------------------
`ifndef FIFO_RANDOM_STRESS_TEST_SV
`define FIFO_RANDOM_STRESS_TEST_SV

class fifo_random_stress_test extends fifo_base_test;

    `uvm_component_utils(fifo_random_stress_test)

    function new(string name = "fifo_random_stress_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

    task run_phase(uvm_phase phase);
        fifo_sim_rw_vseq vseq;
        phase.raise_objection(this);

        wait_slow_cycles(8);

        // Concurrent randomized R/W with random enables and 0..2 cycle idles
        vseq                = fifo_sim_rw_vseq::type_id::create("rand_stress_vseq");
        vseq.prefill_writes = (DEPTH / 3);
        vseq.sim_writes     = (4 * DEPTH);
        vseq.sim_reads      = (4 * DEPTH);
        vseq.wr_mode        = fifo_wr_burst_seq::MODE_RANDOM;
        vseq.force_w_en     = 1'b0;
        vseq.force_r_en     = 1'b0;
        vseq.wr_min_idle    = 0;
        vseq.wr_max_idle    = 2;
        vseq.rd_min_idle    = 0;
        vseq.rd_max_idle    = 2;
        vseq.start(env.vsqr);

        drain_remaining();
        phase.drop_objection(this);
    endtask : run_phase

endclass : fifo_random_stress_test

`endif // FIFO_RANDOM_STRESS_TEST_SV
