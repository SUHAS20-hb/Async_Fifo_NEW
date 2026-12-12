// =============================================================================
// File    : tb_defs.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Global TB width macros, enums, and regression knobs (Part 6.7).
// =============================================================================

`ifndef FIFO_TB_DEFS_SV
`define FIFO_TB_DEFS_SV

`define FIFO_DATA_W          8
`define FIFO_ADDR_W          7
`define FIFO_DEPTH           (1 << `FIFO_ADDR_W)
`define FIFO_PTR_W           (`FIFO_ADDR_W + 1)
`define FIFO_DFLT_NO_OF_DUTS 1
`define FIFO_MAX_DELAY       8
`define FIFO_TIMEOUT_NS      5000000

// Write transaction intent knob (used by sequences & scoreboard/coverage)
typedef enum int {
    WR_GOOD    = 0,
    WR_BAD_OVF = 1,
    WR_IDLE    = 2
} wr_xtn_e;

// Read transaction intent knob (used by sequences & scoreboard/coverage)
typedef enum int {
    RD_GOOD    = 0,
    RD_BAD_UDF = 1,
    RD_IDLE    = 2
} rd_xtn_e;

// Clock frequency/phase regime selector (F-07 / C-09)
typedef enum int {
    CLK_FAST_WR_SLOW_RD = 0,
    CLK_SLOW_WR_FAST_RD = 1,
    CLK_EQUAL_SKEW      = 2
} clk_regime_e;

`endif // FIFO_TB_DEFS_SV
