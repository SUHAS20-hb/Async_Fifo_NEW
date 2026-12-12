// =============================================================================
// File    : fifo_test_pkg.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Top-level testbench package enforcing exact Part 6.9 include order.
// =============================================================================

`timescale 1ns/1ps

package fifo_test_pkg;

    import uvm_pkg::*;
    `include "uvm_macros.svh"

    // 1. Definitions
    `include "tb_defs.sv"

    // 2. Agent transactions and configs
    `include "fifo_wr_xtn.sv"
    `include "fifo_wr_prod_agent_config.sv"
    `include "fifo_rd_xtn.sv"
    `include "fifo_rd_cons_agent_config.sv"

    // 3. Environment config
    `include "fifo_env_config.sv"

    // 4. Agent components (driver, monitor, sequencer, agent, agt_top, seqs)
    `include "fifo_wr_prod_driver.sv"
    `include "fifo_wr_prod_monitor.sv"
    `include "fifo_wr_prod_sequencer.sv"
    `include "fifo_wr_prod_agent.sv"
    `include "fifo_wr_prod_agt_top.sv"
    `include "fifo_wr_prod_seqs.sv"

    `include "fifo_rd_cons_driver.sv"
    `include "fifo_rd_cons_monitor.sv"
    `include "fifo_rd_cons_sequencer.sv"
    `include "fifo_rd_cons_agent.sv"
    `include "fifo_rd_cons_agt_top.sv"
    `include "fifo_rd_cons_seqs.sv"

    // 5. Virtual sequencer and virtual sequences
    `include "fifo_virtual_sequencer.sv"
    `include "fifo_virtual_seqs.sv"

    // 6. Scoreboard and functional coverage
    `include "fifo_scoreboard.sv"
    `include "fifo_coverage.sv"

    // 7. Environment
    `include "fifo_tb.sv"

    // 8. Test library
    `include "fifo_vtest_lib.sv"

endpackage : fifo_test_pkg
