//------------------------------------------------------------------------------
// File        : tb/fifo_rd_agent.sv
// Description : Read-domain UVM agent encapsulating fifo_rd_sequencer,
//               fifo_rd_driver (when UVM_ACTIVE), and fifo_rd_monitor.
//------------------------------------------------------------------------------
`ifndef FIFO_RD_AGENT_SV
`define FIFO_RD_AGENT_SV

class fifo_rd_agent extends uvm_agent;

    `uvm_component_utils(fifo_rd_agent)

    fifo_rd_sequencer                     sqr;
    fifo_rd_driver                        drv;
    fifo_rd_monitor                       mon;
    uvm_analysis_port #(fifo_rd_seq_item) rd_ap;

    function new(string name = "fifo_rd_agent", uvm_component parent = null);
        super.new(name, parent);
        rd_ap = new("rd_ap", this);
    endfunction : new

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        mon = fifo_rd_monitor::type_id::create("mon", this);
        if (get_is_active() == UVM_ACTIVE) begin
            sqr = fifo_rd_sequencer::type_id::create("sqr", this);
            drv = fifo_rd_driver::type_id::create("drv", this);
        end
    endfunction : build_phase

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        mon.rd_ap.connect(rd_ap);
        if (get_is_active() == UVM_ACTIVE) begin
            drv.seq_item_port.connect(sqr.seq_item_export);
        end
    endfunction : connect_phase

endclass : fifo_rd_agent

`endif // FIFO_RD_AGENT_SV
