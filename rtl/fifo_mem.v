// =============================================================================
// File    : fifo_mem.v
// Project : Async FIFO (Verilog-2001 RTL)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Dual-clock FIFO RAM storage array with registered read output.
//           Stage : D4 Verilog-2001 RTL
// =============================================================================

`default_nettype none

module fifo_mem #(
    parameter DATA_WIDTH = 8,
    parameter ADDR_WIDTH = 7,
    parameter DEPTH      = (1 << ADDR_WIDTH)
)(
    input  wire                  w_clk_i,
    input  wire                  w_rst_n_i,
    input  wire                  w_en_i,
    input  wire [ADDR_WIDTH-1:0] w_addr_i,
    input  wire [DATA_WIDTH-1:0] w_data_i,
    input  wire                  r_clk_i,
    input  wire                  r_rst_n_i,
    input  wire                  r_en_i,
    input  wire [ADDR_WIDTH-1:0] r_addr_i,
    output wire [DATA_WIDTH-1:0] r_data_o
);

    reg [DATA_WIDTH-1:0] mem_q [0:DEPTH-1];
    reg [DATA_WIDTH-1:0] r_data_q;
    integer idx;

    // Write port: reset clears array per arch_spec.md Req 6; write stores one word.
    always @(posedge w_clk_i or negedge w_rst_n_i) begin
        if (!w_rst_n_i) begin
            for (idx = 0; idx < DEPTH; idx = idx + 1) begin
                mem_q[idx] <= {DATA_WIDTH{1'b0}};
            end
        end else if (w_en_i) begin
            mem_q[w_addr_i] <= w_data_i;
        end
    end

    // Read port: registered 1-cycle read output for clean timing closure.
    always @(posedge r_clk_i or negedge r_rst_n_i) begin
        if (!r_rst_n_i) begin
            r_data_q <= {DATA_WIDTH{1'b0}};
        end else if (r_en_i) begin
            r_data_q <= mem_q[r_addr_i];
        end
    end

    assign r_data_o = r_data_q;

endmodule

`default_nettype wire
