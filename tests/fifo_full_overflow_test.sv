//------------------------------------------------------------------------------
// File        : tests/fifo_full_overflow_test.sv
// Description : Directed test for F-03 (W-03, C-02, C-05, C-06, A-03): fills all
//               DEPTH entries, drives 20 extra writes while full=1, then drains
//               all DEPTH bytes to prove none were overwritten or lost.
//------------------------------------------------------------------------------
`ifndef FIFO_FULL_OVERFLOW_TEST_SV
`define FIFO_FULL_OVERFLOW_TEST_SV

class fifo_full_overflow_test extends fifo_base_test;

    `uvm_component_utils(fifo_full_overflow_test)

    function new(string name = "fifo_full_overflow_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);

        wait_slow_cycles(8);
        // Write DEPTH + 20 items while reader stays idle -> hits full & overflow block.
        run_wr_burst(DEPTH + 20, fifo_wr_burst_seq::MODE_INCR);
        wait_slow_cycles(6);

        // Drain exact DEPTH items (plus 4 extra reads to verify full->not-full & empty).
        run_rd_burst(DEPTH + 4);
        drain_remaining();

        phase.drop_objection(this);
    endtask : run_phase

endclass : fifo_full_overflow_test

`endif // FIFO_FULL_OVERFLOW_TEST_SV
