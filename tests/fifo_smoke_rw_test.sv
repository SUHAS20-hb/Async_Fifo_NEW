//------------------------------------------------------------------------------
// File        : tests/fifo_smoke_rw_test.sv
// Description : Smoke test for F-02 (W-02): writes 16 sequential bytes, waits
//               for 2-FF CDC sync, reads all 16 bytes, and verifies ordering.
//------------------------------------------------------------------------------
`ifndef FIFO_SMOKE_RW_TEST_SV
`define FIFO_SMOKE_RW_TEST_SV

class fifo_smoke_rw_test extends fifo_base_test;

    `uvm_component_utils(fifo_smoke_rw_test)

    function new(string name = "fifo_smoke_rw_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);

        // Wait past initial startup reset before driving stimulus.
        wait_slow_cycles(8);
        run_wr_burst(16, fifo_wr_burst_seq::MODE_INCR);
        wait_slow_cycles(6);
        run_rd_burst(16);
        drain_remaining();

        phase.drop_objection(this);
    endtask : run_phase

endclass : fifo_smoke_rw_test

`endif // FIFO_SMOKE_RW_TEST_SV
