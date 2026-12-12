// =============================================================================
// File    : fifo_env_config.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Environment configuration flags, agent config arrays, and knobs.
// =============================================================================

class fifo_env_config extends uvm_object;

    `uvm_object_utils(fifo_env_config)

    //--------------------------------------------------------------------------
    // Agent config handles (sized by no_of_duts)
    //--------------------------------------------------------------------------
    fifo_wr_prod_agent_config m_wr_cfg[];
    fifo_rd_cons_agent_config m_rd_cfg[];

    //--------------------------------------------------------------------------
    // Environment topology & feature flags (Part 6.4)
    //--------------------------------------------------------------------------
    int          no_of_duts              = `FIFO_DFLT_NO_OF_DUTS;
    bit          has_fifo_wr_prod_agent  = 1'b1;
    bit          has_fifo_rd_cons_agent  = 1'b1;
    bit          has_scoreboard          = 1'b1;
    bit          has_virtual_sequencer   = 1'b1;
    bit          has_functional_coverage = 1'b1;

    //--------------------------------------------------------------------------
    // Runtime scenario metadata knobs
    //--------------------------------------------------------------------------
    clk_regime_e clk_regime              = CLK_FAST_WR_SLOW_RD;

    //--------------------------------------------------------------------------
    // Extern method prototypes
    //--------------------------------------------------------------------------
    extern function new(string name = "fifo_env_config");

endclass : fifo_env_config

//----------------- new method -------------------//
function fifo_env_config::new(string name = "fifo_env_config");
    super.new(name);
endfunction : new
