// =============================================================================
// File    : fifo_wr_prod_agent.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Write-producer UVM agent encapsulating monitor, driver, sequencer.
// =============================================================================

class fifo_wr_prod_agent extends uvm_agent;

    `uvm_component_utils(fifo_wr_prod_agent)

    //--------------------------------------------------------------------------
    // Handles
    //--------------------------------------------------------------------------
    fifo_wr_prod_agent_config m_cfg;
    fifo_wr_prod_monitor      monh;
    fifo_wr_prod_sequencer    seqrh;
    fifo_wr_prod_driver       drvh;

    //--------------------------------------------------------------------------
    // Extern method prototypes
    //--------------------------------------------------------------------------
    extern function new(string name = "fifo_wr_prod_agent", uvm_component parent = null);
    extern function void build_phase(uvm_phase phase);
    extern function void connect_phase(uvm_phase phase);

endclass : fifo_wr_prod_agent

//----------------- new method -------------------//
function fifo_wr_prod_agent::new(string name = "fifo_wr_prod_agent", uvm_component parent = null);
    super.new(name, parent);
endfunction : new

//----------------- build_phase method -------------------//
function void fifo_wr_prod_agent::build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(fifo_wr_prod_agent_config)::get(this, "", "fifo_wr_prod_agent_config", m_cfg)) begin
        `uvm_fatal("FIFO_WR_PROD_AGENT", "cannot get() m_cfg from uvm_config_db. Have you set() it?")
    end

    monh = fifo_wr_prod_monitor::type_id::create("monh", this);
    if (m_cfg.is_active == UVM_ACTIVE) begin
        seqrh = fifo_wr_prod_sequencer::type_id::create("seqrh", this);
        drvh  = fifo_wr_prod_driver::type_id::create("drvh", this);
    end
endfunction : build_phase

//----------------- connect_phase method -------------------//
function void fifo_wr_prod_agent::connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    if (m_cfg.is_active == UVM_ACTIVE) begin
        drvh.seq_item_port.connect(seqrh.seq_item_export);
    end
endfunction : connect_phase
