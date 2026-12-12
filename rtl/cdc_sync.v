// =============================================================================
// File    : cdc_sync.v
// Project : Async FIFO (Verilog-2001 RTL)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Dedicated 2-FF asynchronous clock-domain-crossing synchronizer.
//           Stage : D4 Verilog-2001 RTL
// =============================================================================

`default_nettype none

module cdc_sync #(
    parameter WIDTH   = 8,
    parameter RST_VAL = {WIDTH{1'b0}}
)(
    input  wire             dst_clk_i,
    input  wire             dst_rst_n_i,
    input  wire [WIDTH-1:0] async_i,
    output wire [WIDTH-1:0] sync_o
);

    // Two back-to-back flip-flops give a cross-domain signal one full clock
    // cycle to settle from metastability before downstream logic uses it.
    reg [WIDTH-1:0] sync_s1_q;
    reg [WIDTH-1:0] sync_s2_q;

    always @(posedge dst_clk_i or negedge dst_rst_n_i) begin
        if (!dst_rst_n_i) begin
            sync_s1_q <= RST_VAL;
            sync_s2_q <= RST_VAL;
        end else begin
            sync_s1_q <= async_i;
            sync_s2_q <= sync_s1_q;
        end
    end

    assign sync_o = sync_s2_q;

endmodule

`default_nettype wire
