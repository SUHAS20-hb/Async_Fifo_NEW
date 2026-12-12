// =============================================================================
// File    : async_fifo_defs.vh
// Project : Async FIFO (Verilog-2001 RTL)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Compile-time default width macros and sizing helpers for async_fifo.
// =============================================================================

`ifndef ASYNC_FIFO_DEFS_VH
`define ASYNC_FIFO_DEFS_VH

`define AFIFO_DFLT_DATA_WIDTH 8
`define AFIFO_DFLT_ADDR_WIDTH 7
`define AFIFO_PTR_WIDTH(aw)   ((aw) + 1)
`define AFIFO_DEPTH(aw)       (1 << (aw))

`endif // ASYNC_FIFO_DEFS_VH
