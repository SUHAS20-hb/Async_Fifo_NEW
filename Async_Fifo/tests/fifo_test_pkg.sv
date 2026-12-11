//------------------------------------------------------------------------------
// File        : tests/fifo_test_pkg.sv
// Description : UVM test package bundling sequences, base test, and all 10
//               V-plan traceability tests (F-01 through F-10).
//------------------------------------------------------------------------------
`ifndef FIFO_TEST_PKG_SV
`define FIFO_TEST_PKG_SV

`ifndef FIFO_DATA_WIDTH
  `define FIFO_DATA_WIDTH 8
`endif

`ifndef FIFO_ADDR_WIDTH
  `define FIFO_ADDR_WIDTH 7
`endif

package fifo_test_pkg;

    import uvm_pkg::*;
    `include "uvm_macros.svh"
    import fifo_tb_pkg::*;

    `include "fifo_wr_burst_seq.sv"
    `include "fifo_rd_burst_seq.sv"
    `include "fifo_sim_rw_vseq.sv"

    `include "fifo_base_test.sv"
    `include "fifo_reset_test.sv"
    `include "fifo_smoke_rw_test.sv"
    `include "fifo_full_overflow_test.sv"
    `include "fifo_empty_underflow_test.sv"
    `include "fifo_wraparound_test.sv"
    `include "fifo_async_clocks_test.sv"
    `include "fifo_data_patterns_test.sv"
    `include "fifo_random_stress_test.sv"
    `include "fifo_param_sweep_test.sv"
    `include "fifo_mid_reset_test.sv"

endpackage : fifo_test_pkg

`endif // FIFO_TEST_PKG_SV
