// =============================================================================
// File    : fifo_virtual_sequencer.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Virtual sequencer holding sub-sequencer arrays per DUT instance.
// =============================================================================

class fifo_virtual_sequencer extends uvm_sequencer #(uvm_sequence_item);

    `uvm_component_utils(fifo_virtual_sequencer)

    //--------------------------------------------------------------------------
    // Sub-sequencer arrays & env config handle
    //--------------------------------------------------------------------------
    fifo_wr_prod_sequencer wr_seqrh[];
    fifo_rd_cons_sequencer rd_seqrh[];
    fifo_env_config        m_cfg;

    //--------------------------------------------------------------------------
    // Extern method prototypes
    //--------------------------------------------------------------------------
    extern function new(string name = "fifo_virtual_sequencer", uvm_component parent = null);
    extern function void build_phase(uvm_phase phase);

endclass : fifo_virtual_sequencer

//----------------- new method -------------------//
function fifo_virtual_sequencer::new(string name = "fifo_virtual_sequencer", uvm_component parent = null);
    super.new(name, parent);
endfunction : new

//----------------- build_phase method -------------------//
function void fifo_virtual_sequencer::build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(fifo_env_config)::get(this, "", "fifo_env_config", m_cfg)) begin
        `uvm_fatal("FIFO_VSEQR", "cannot get() m_cfg from uvm_config_db. Have you set() it?")
    end
    wr_seqrh = new[m_cfg.no_of_duts];
    rd_seqrh = new[m_cfg.no_of_duts];
endfunction : build_phase
