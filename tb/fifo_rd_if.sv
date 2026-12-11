//------------------------------------------------------------------------------
// File        : tb/fifo_rd_if.sv
// Description : Read-domain SystemVerilog interface for async_fifo.
//               Bundles all signals belonging to the fr_clk / r_res domain.
//------------------------------------------------------------------------------
interface fifo_rd_if #(
    parameter int DATA_WIDTH = 8
) (
    // Clock and reset are inputs driven solely by tb_top so no agent or driver
    // accidentally creates a multiple-driver conflict on fr_clk or r_res.
    input logic fr_clk,
    input logic r_res
);

    // 4-state 'logic' is used instead of 2-state 'bit' so X/Z values at
    // startup or on faulty DUT reads (dout/empty) remain visible to SVA.
    logic                  r_en;
    logic                  empty;
    logic                  underflow;
    logic [DATA_WIDTH-1:0] dout;

endinterface : fifo_rd_if
