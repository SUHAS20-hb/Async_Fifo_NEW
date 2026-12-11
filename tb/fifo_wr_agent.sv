//------------------------------------------------------------------------------
// File        : tb/fifo_wr_agent.sv
// Description : Write-domain UVM agent encapsulating fifo_wr_sequencer,
//               fifo_wr_driver (when UVM_ACTIVE), and fifo_wr_monitor.
//------------------------------------------------------------------------------
`ifndef FIFO_WR_AGENT_SV
`define FIFO_WR_AGENT_SV

class fifo_wr_agent extends uvm_agent;

    `uvm_component_utils(fifo_wr_agent)

    fifo_wr_sequencer                     sqr;
    fifo_wr_driver                        drv;
    fifo_wr_monitor                       mon;
    uvm_analysis_port #(fifo_wr_seq_item) wr_ap;

    function new(string name = "fifo_wr_agent", uvm_component parent = null);
        super.new(name, parent);
        wr_ap = new("wr_ap", this);
    endfunction : new

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        mon = fifo_wr_monitor::type_id::create("mon", this);
        if (get_is_active() == UVM_ACTIVE) begin
            sqr = fifo_wr_sequencer::type_id::create("sqr", this);
            drv = fifo_wr_driver::type_id::create("drv", this);
        end
    endfunction : build_phase

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        mon.wr_ap.connect(wr_ap);
        if (get_is_active() == UVM_ACTIVE) begin
            drv.seq_item_port.connect(sqr.seq_item_export);
        end
    endfunction : connect_phase

endclass : fifo_wr_agent

`endif // FIFO_WR_AGENT_SV
