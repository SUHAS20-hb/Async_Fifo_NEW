//------------------------------------------------------------------------------
// File        : tests/fifo_wraparound_test.sv
// Description : Directed test for F-05 (W-05, C-07, A-06, A-07, A-08): streams
//               more than 2*DEPTH bytes concurrently so both write and read
//               pointers wrap across DEPTH (0x7F->0x80) and 2*DEPTH (0xFF->0x00).
//------------------------------------------------------------------------------
`ifndef FIFO_WRAPAROUND_TEST_SV
`define FIFO_WRAPAROUND_TEST_SV

class fifo_wraparound_test extends fifo_base_test;

    `uvm_component_utils(fifo_wraparound_test)

    function new(string name = "fifo_wraparound_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

    task run_phase(uvm_phase phase);
        fifo_sim_rw_vseq vseq;
        phase.raise_objection(this);

        wait_slow_cycles(8);
        vseq                = fifo_sim_rw_vseq::type_id::create("wrap_vseq");
        vseq.prefill_writes = (DEPTH / 4);
        vseq.sim_writes     = (2 * DEPTH) + 64;
        vseq.sim_reads      = (2 * DEPTH) + 64;
        vseq.wr_mode        = fifo_wr_burst_seq::MODE_INCR;
        vseq.force_w_en     = 1'b1;
        vseq.force_r_en     = 1'b1;
        vseq.start(env.vsqr);

        drain_remaining();
        phase.drop_objection(this);
    endtask : run_phase

endclass : fifo_wraparound_test

`endif // FIFO_WRAPAROUND_TEST_SV
