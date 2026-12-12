// =============================================================================
// File    : fifo_rd_cons_sequencer.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : UVM sequencer forwarding fifo_rd_xtn items to read driver.
// =============================================================================

class fifo_rd_cons_sequencer extends uvm_sequencer #(fifo_rd_xtn);

    `uvm_component_utils(fifo_rd_cons_sequencer)

    //--------------------------------------------------------------------------
    // Extern method prototypes
    //--------------------------------------------------------------------------
    extern function new(string name = "fifo_rd_cons_sequencer", uvm_component parent = null);

endclass : fifo_rd_cons_sequencer

//----------------- new method -------------------//
function fifo_rd_cons_sequencer::new(string name = "fifo_rd_cons_sequencer", uvm_component parent = null);
    super.new(name, parent);
endfunction : new
