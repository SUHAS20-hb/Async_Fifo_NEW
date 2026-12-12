// =============================================================================
// File    : w_ptr_handler.v
// Project : Async FIFO (Verilog-2001 RTL)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Write-domain binary/Gray pointer, full flag, and overflow handler.
//           Stage : D4 Verilog-2001 RTL
// =============================================================================

`default_nettype none

module w_ptr_handler #(
    parameter ADDR_WIDTH = 7,
    parameter PTR_WIDTH  = ADDR_WIDTH + 1
)(
    input  wire                  w_clk_i,
    input  wire                  w_rst_n_i,
    input  wire                  w_en_i,
    input  wire [PTR_WIDTH-1:0]  sync_g_rptr_i,
    output wire                  w_fire_o,
    output wire [ADDR_WIDTH-1:0] w_addr_o,
    output wire [PTR_WIDTH-1:0]  g_wptr_o,
    output wire                  full_o,
    output wire                  overflow_o
);

    reg  [PTR_WIDTH-1:0] b_wptr_q;
    reg  [PTR_WIDTH-1:0] g_wptr_q;
    reg                  full_q;
    reg                  overflow_q;

    wire [PTR_WIDTH-1:0] b_wptr_next;
    wire [PTR_WIDTH-1:0] g_wptr_next;
    wire [PTR_WIDTH-1:0] full_cmp_gray;
    wire                 full_next;
    wire                 overflow_next;

    // Accept a write only when enabled and FIFO is not full.
    assign w_fire_o      = w_en_i & (~full_q);
    assign b_wptr_next   = b_wptr_q + {{(PTR_WIDTH-1){1'b0}}, w_fire_o};
    assign g_wptr_next   = {1'b0, b_wptr_next[PTR_WIDTH-1:1]} ^ b_wptr_next;

    // Full in Gray code: top two bits inverted (1 lap ahead), lower bits match.
    assign full_cmp_gray = {~sync_g_rptr_i[PTR_WIDTH-1:PTR_WIDTH-2], sync_g_rptr_i[PTR_WIDTH-3:0]};
    assign full_next     = (g_wptr_next == full_cmp_gray);

    // 1-cycle registered error pulse when producer writes while full.
    assign overflow_next = w_en_i & full_q;

    always @(posedge w_clk_i or negedge w_rst_n_i) begin
        if (!w_rst_n_i) begin
            b_wptr_q   <= {PTR_WIDTH{1'b0}};
            g_wptr_q   <= {PTR_WIDTH{1'b0}};
            full_q     <= 1'b0;
            overflow_q <= 1'b0;
        end else begin
            b_wptr_q   <= b_wptr_next;
            g_wptr_q   <= g_wptr_next;
            full_q     <= full_next;
            overflow_q <= overflow_next;
        end
    end

    assign w_addr_o   = b_wptr_q[ADDR_WIDTH-1:0];
    assign g_wptr_o   = g_wptr_q;
    assign full_o     = full_q;
    assign overflow_o = overflow_q;

endmodule

`default_nettype wire
