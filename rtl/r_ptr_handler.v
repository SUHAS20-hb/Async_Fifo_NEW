// =============================================================================
// File    : r_ptr_handler.v
// Project : Async FIFO (Verilog-2001 RTL)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Read-domain binary/Gray pointer, empty flag, and underflow handler.
//           Stage : D4 Verilog-2001 RTL
// =============================================================================

`default_nettype none

module r_ptr_handler #(
    parameter ADDR_WIDTH = 7,
    parameter PTR_WIDTH  = ADDR_WIDTH + 1
)(
    input  wire                  r_clk_i,
    input  wire                  r_rst_n_i,
    input  wire                  r_en_i,
    input  wire [PTR_WIDTH-1:0]  sync_g_wptr_i,
    output wire                  r_fire_o,
    output wire [ADDR_WIDTH-1:0] r_addr_o,
    output wire [PTR_WIDTH-1:0]  g_rptr_o,
    output wire                  empty_o,
    output wire                  underflow_o
);

    reg  [PTR_WIDTH-1:0] b_rptr_q;
    reg  [PTR_WIDTH-1:0] g_rptr_q;
    reg                  empty_q;
    reg                  underflow_q;

    wire [PTR_WIDTH-1:0] b_rptr_next;
    wire [PTR_WIDTH-1:0] g_rptr_next;
    wire                 empty_next;
    wire                 underflow_next;

    // Accept a read only when enabled and FIFO is not empty.
    assign r_fire_o       = r_en_i & (~empty_q);
    assign b_rptr_next    = b_rptr_q + {{(PTR_WIDTH-1){1'b0}}, r_fire_o};
    assign g_rptr_next    = {1'b0, b_rptr_next[PTR_WIDTH-1:1]} ^ b_rptr_next;

    // Empty when next Gray read pointer catches up to synchronized write pointer.
    assign empty_next     = (g_rptr_next == sync_g_wptr_i);

    // 1-cycle registered error pulse when consumer reads while empty.
    assign underflow_next = r_en_i & empty_q;

    always @(posedge r_clk_i or negedge r_rst_n_i) begin
        if (!r_rst_n_i) begin
            b_rptr_q    <= {PTR_WIDTH{1'b0}};
            g_rptr_q    <= {PTR_WIDTH{1'b0}};
            empty_q     <= 1'b1;
            underflow_q <= 1'b0;
        end else begin
            b_rptr_q    <= b_rptr_next;
            g_rptr_q    <= g_rptr_next;
            empty_q     <= empty_next;
            underflow_q <= underflow_next;
        end
    end

    assign r_addr_o    = b_rptr_q[ADDR_WIDTH-1:0];
    assign g_rptr_o    = g_rptr_q;
    assign empty_o     = empty_q;
    assign underflow_o = underflow_q;

endmodule

`default_nettype wire
