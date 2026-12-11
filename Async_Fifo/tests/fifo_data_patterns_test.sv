//------------------------------------------------------------------------------
// File        : tests/fifo_data_patterns_test.sv
// Description : Directed + random payload test for F-07 (C-09): exercises
//               0x00, 0xFF, 0xAA, 0x55, walking-1, walking-0, and random bytes.
//------------------------------------------------------------------------------
`ifndef FIFO_DATA_PATTERNS_TEST_SV
`define FIFO_DATA_PATTERNS_TEST_SV

class fifo_data_patterns_test extends fifo_base_test;

    `uvm_component_utils(fifo_data_patterns_test)

    function new(string name = "fifo_data_patterns_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

    task run_phase(uvm_phase phase);
        int unsigned corner_cnt;
        phase.raise_objection(this);

        wait_slow_cycles(8);
        // 4 fixed corners + DATA_WIDTH walk-1 + DATA_WIDTH walk-0 + 64 random
        corner_cnt = 4 + (2 * `FIFO_DATA_WIDTH) + 64;

        run_wr_burst(corner_cnt, fifo_wr_burst_seq::MODE_CORNERS);
        wait_slow_cycles(6);
        run_rd_burst(corner_cnt);
        drain_remaining();

        phase.drop_objection(this);
    endtask : run_phase

endclass : fifo_data_patterns_test

`endif // FIFO_DATA_PATTERNS_TEST_SV
