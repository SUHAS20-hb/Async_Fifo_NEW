//------------------------------------------------------------------------------
// File        : tests/fifo_empty_underflow_test.sv
// Description : Directed test for F-04 (W-04, C-03, C-06, A-04, A-05): drives
//               r_en=1 while empty=1 before and after valid reads to verify
//               pointer freeze and dout hold behavior.
//------------------------------------------------------------------------------
`ifndef FIFO_EMPTY_UNDERFLOW_TEST_SV
`define FIFO_EMPTY_UNDERFLOW_TEST_SV

class fifo_empty_underflow_test extends fifo_base_test;

    `uvm_component_utils(fifo_empty_underflow_test)

    function new(string name = "fifo_empty_underflow_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);

        wait_slow_cycles(8);
        // 1. Attempt reads on initially empty FIFO (dout should stay 0).
        run_rd_burst(10);
        wait_slow_cycles(4);

        // 2. Write 16 bytes, wait for empty to clear, then read 26 cycles
        //    so the last 10 reads occur after drain while dout holds last byte.
        run_wr_burst(16, fifo_wr_burst_seq::MODE_INCR);
        wait_slow_cycles(6);
        run_rd_burst(26);
        drain_remaining();

        phase.drop_objection(this);
    endtask : run_phase

endclass : fifo_empty_underflow_test

`endif // FIFO_EMPTY_UNDERFLOW_TEST_SV
