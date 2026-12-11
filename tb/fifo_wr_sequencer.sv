//------------------------------------------------------------------------------
// File        : tb/fifo_wr_sequencer.sv
// Description : Write-domain UVM sequencer routing fifo_wr_seq_item objects
//               from sequences to fifo_wr_driver.
//------------------------------------------------------------------------------
`ifndef FIFO_WR_SEQUENCER_SV
`define FIFO_WR_SEQUENCER_SV

class fifo_wr_sequencer extends uvm_sequencer #(fifo_wr_seq_item);

    `uvm_component_utils(fifo_wr_sequencer)

    function new(string name = "fifo_wr_sequencer", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

endclass : fifo_wr_sequencer

`endif // FIFO_WR_SEQUENCER_SV
