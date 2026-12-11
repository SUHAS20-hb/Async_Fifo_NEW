//------------------------------------------------------------------------------
// File        : tb/fifo_wr_if.sv
// Description : Write-domain SystemVerilog interface for async_fifo.
//               Bundles all signals belonging to the fw_clk / w_res domain.
//------------------------------------------------------------------------------
interface fifo_wr_if #(
    parameter int DATA_WIDTH = 8
) (
    // Clock and reset are inputs driven solely by tb_top so no agent or driver
    // accidentally creates a multiple-driver conflict on fw_clk or w_res.
    input logic fw_clk,
    input logic w_res
);

    // 4-state 'logic' is used instead of 2-state 'bit' so X/Z values at
    // startup or on DUT faults remain visible to SVA and monitor checks.
    logic                  w_en;
    logic [DATA_WIDTH-1:0] din;
    logic                  full;
    logic                  overflow;

endinterface : fifo_wr_if
