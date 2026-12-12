// =============================================================================
// File    : fifo_wr_prod_sequencer.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : UVM sequencer forwarding fifo_wr_xtn items to write driver.
// =============================================================================

class fifo_wr_prod_sequencer extends uvm_sequencer #(fifo_wr_xtn);

    `uvm_component_utils(fifo_wr_prod_sequencer)

    //--------------------------------------------------------------------------
    // Extern method prototypes
    //--------------------------------------------------------------------------
    extern function new(string name = "fifo_wr_prod_sequencer", uvm_component parent = null);

endclass : fifo_wr_prod_sequencer

//----------------- new method -------------------//
function fifo_wr_prod_sequencer::new(string name = "fifo_wr_prod_sequencer", uvm_component parent = null);
    super.new(name, parent);
endfunction : new
