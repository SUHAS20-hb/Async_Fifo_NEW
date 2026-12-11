//------------------------------------------------------------------------------
// File        : tb/fifo_tb_pkg.sv
// Description : UVM testbench package bundling all core TB components (items,
//               agents, scoreboard, coverage, virtual sequencer, and env) in
//               compile-safe dependency order.
//------------------------------------------------------------------------------
`ifndef FIFO_TB_PKG_SV
`define FIFO_TB_PKG_SV

`ifndef FIFO_DATA_WIDTH
  `define FIFO_DATA_WIDTH 8
`endif

`ifndef FIFO_ADDR_WIDTH
  `define FIFO_ADDR_WIDTH 7
`endif

package fifo_tb_pkg;

    import uvm_pkg::*;
    `include "uvm_macros.svh"

    `include "fifo_wr_seq_item.sv"
    `include "fifo_rd_seq_item.sv"
    `include "fifo_wr_sequencer.sv"
    `include "fifo_wr_driver.sv"
    `include "fifo_wr_monitor.sv"
    `include "fifo_wr_agent.sv"
    `include "fifo_rd_sequencer.sv"
    `include "fifo_rd_driver.sv"
    `include "fifo_rd_monitor.sv"
    `include "fifo_rd_agent.sv"
    `include "fifo_scoreboard.sv"
    `include "fifo_coverage.sv"
    `include "fifo_vsequencer.sv"
    `include "fifo_env.sv"

endpackage : fifo_tb_pkg

`endif // FIFO_TB_PKG_SV
