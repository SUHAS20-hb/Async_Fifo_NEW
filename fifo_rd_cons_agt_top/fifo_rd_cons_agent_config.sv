// =============================================================================
// File    : fifo_rd_cons_agent_config.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Read-consumer agent configuration (vif, is_active, counters).
// =============================================================================

class fifo_rd_cons_agent_config extends uvm_object;

    `uvm_object_utils(fifo_rd_cons_agent_config)

    //--------------------------------------------------------------------------
    // Virtual interface handle and mode
    //--------------------------------------------------------------------------
    virtual fifo_rd_if      vif;
    uvm_active_passive_enum is_active = UVM_ACTIVE;

    //--------------------------------------------------------------------------
    // Agent statistics counters
    //--------------------------------------------------------------------------
    int                     mon_rcvd_xtn_cnt  = 0;
    int                     drv_data_sent_cnt = 0;

    //--------------------------------------------------------------------------
    // Extern method prototypes
    //--------------------------------------------------------------------------
    extern function new(string name = "fifo_rd_cons_agent_config");

endclass : fifo_rd_cons_agent_config

//----------------- new method -------------------//
function fifo_rd_cons_agent_config::new(string name = "fifo_rd_cons_agent_config");
    super.new(name);
endfunction : new
