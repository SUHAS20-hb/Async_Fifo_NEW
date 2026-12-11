//------------------------------------------------------------------------------
// File        : tb/fifo_rd_sequencer.sv
// Description : Read-domain UVM sequencer routing fifo_rd_seq_item objects
//               from sequences to fifo_rd_driver.
//------------------------------------------------------------------------------
`ifndef FIFO_RD_SEQUENCER_SV
`define FIFO_RD_SEQUENCER_SV

class fifo_rd_sequencer extends uvm_sequencer #(fifo_rd_seq_item);

    `uvm_component_utils(fifo_rd_sequencer)

    function new(string name = "fifo_rd_sequencer", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

endclass : fifo_rd_sequencer

`endif // FIFO_RD_SEQUENCER_SV
