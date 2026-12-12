// =============================================================================
// File    : fifo_wr_prod_agt_top.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Top-level uvm_env wrapper instantiating fifo_wr_prod_agent.
// =============================================================================

class fifo_wr_prod_agt_top extends uvm_env;

    `uvm_component_utils(fifo_wr_prod_agt_top)

    //--------------------------------------------------------------------------
    // Agent handle
    //--------------------------------------------------------------------------
    fifo_wr_prod_agent agnth;

    //--------------------------------------------------------------------------
    // Extern method prototypes
    //--------------------------------------------------------------------------
    extern function new(string name = "fifo_wr_prod_agt_top", uvm_component parent = null);
    extern function void build_phase(uvm_phase phase);

endclass : fifo_wr_prod_agt_top

//----------------- new method -------------------//
function fifo_wr_prod_agt_top::new(string name = "fifo_wr_prod_agt_top", uvm_component parent = null);
    super.new(name, parent);
endfunction : new

//----------------- build_phase method -------------------//
function void fifo_wr_prod_agt_top::build_phase(uvm_phase phase);
    super.build_phase(phase);
    agnth = fifo_wr_prod_agent::type_id::create("agnth", this);
endfunction : build_phase
