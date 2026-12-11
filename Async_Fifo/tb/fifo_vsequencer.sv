//------------------------------------------------------------------------------
// File        : tb/fifo_vsequencer.sv
// Description : Virtual sequencer coordinating write and read sequences across
//               fifo_wr_sequencer and fifo_rd_sequencer.
//------------------------------------------------------------------------------
`ifndef FIFO_VSEQUENCER_SV
`define FIFO_VSEQUENCER_SV

class fifo_vsequencer extends uvm_sequencer;

    `uvm_component_utils(fifo_vsequencer)

    fifo_wr_sequencer wr_sqr;
    fifo_rd_sequencer rd_sqr;

    function new(string name = "fifo_vsequencer", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

endclass : fifo_vsequencer

`endif // FIFO_VSEQUENCER_SV
