//------------------------------------------------------------------------------
// File        : tests/fifo_reset_test.sv
// Description : Directed test for F-01 (W-01, C-01, A-01, A-02): startup async
//               reset holds full=0, empty=1, dout=0 and stays X-free idle.
//------------------------------------------------------------------------------
`ifndef FIFO_RESET_TEST_SV
`define FIFO_RESET_TEST_SV

class fifo_reset_test extends fifo_base_test;

    `uvm_component_utils(fifo_reset_test)

    function new(string name = "fifo_reset_test", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

    function void build_phase(uvm_phase phase);
        // Reset-only test performs zero data transfers intentionally.
        uvm_config_db #(bit)::set(this, "env.sb", "allow_zero_transfers", 1'b1);
        super.build_phase(phase);
    endfunction : build_phase

    task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        // Hold idle long enough to cover reset assertion, release, and 20 idle clocks.
        wait_slow_cycles(25);
        phase.drop_objection(this);
    endtask : run_phase

endclass : fifo_reset_test

`endif // FIFO_RESET_TEST_SV
