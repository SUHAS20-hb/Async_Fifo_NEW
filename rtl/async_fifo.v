// =============================================================================
// File    : async_fifo.v
// Project : Async FIFO (Verilog-2001 RTL)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Structural top-level wrapper for dual-clock asynchronous FIFO.
//           Stage : D4 Verilog-2001 RTL
// =============================================================================

`include "async_fifo_defs.vh"
`default_nettype none

module async_fifo #(
    parameter DATA_WIDTH = `AFIFO_DFLT_DATA_WIDTH,
    parameter ADDR_WIDTH = `AFIFO_DFLT_ADDR_WIDTH
)(
    input  wire                  fw_clk,
    input  wire                  fr_clk,
    input  wire                  w_res,
    input  wire                  r_res,
    input  wire                  w_en,
    input  wire                  r_en,
    input  wire [DATA_WIDTH-1:0] din,
    output wire                  full,
    output wire                  empty,
    output wire                  overflow,
    output wire                  underflow,
    output wire [DATA_WIDTH-1:0] dout
);

    localparam DEPTH     = `AFIFO_DEPTH(ADDR_WIDTH);
    localparam PTR_WIDTH = `AFIFO_PTR_WIDTH(ADDR_WIDTH);

    // Domain-tagged inter-module wires (fw_ = write clock, fr_ = read clock).
    wire                  fw_w_fire;
    wire [ADDR_WIDTH-1:0] fw_w_addr;
    wire [PTR_WIDTH-1:0]  fw_g_wptr;
    wire [PTR_WIDTH-1:0]  fw_sync_g_rptr;

    wire                  fr_r_fire;
    wire [ADDR_WIDTH-1:0] fr_r_addr;
    wire [PTR_WIDTH-1:0]  fr_g_rptr;
    wire [PTR_WIDTH-1:0]  fr_sync_g_wptr;

    // 2-FF CDC synchronizers isolate asynchronous Gray pointer crossings.
    cdc_sync #(
        .WIDTH   (PTR_WIDTH),
        .RST_VAL ({PTR_WIDTH{1'b0}})
    ) u_sync_r2w (
        .dst_clk_i   (fw_clk),
        .dst_rst_n_i (w_res),
        .async_i     (fr_g_rptr),
        .sync_o      (fw_sync_g_rptr)
    );

    cdc_sync #(
        .WIDTH   (PTR_WIDTH),
        .RST_VAL ({PTR_WIDTH{1'b0}})
    ) u_sync_w2r (
        .dst_clk_i   (fr_clk),
        .dst_rst_n_i (r_res),
        .async_i     (fw_g_wptr),
        .sync_o      (fr_sync_g_wptr)
    );

    w_ptr_handler #(
        .ADDR_WIDTH (ADDR_WIDTH),
        .PTR_WIDTH  (PTR_WIDTH)
    ) u_w_ptr_handler (
        .w_clk_i       (fw_clk),
        .w_rst_n_i     (w_res),
        .w_en_i        (w_en),
        .sync_g_rptr_i (fw_sync_g_rptr),
        .w_fire_o      (fw_w_fire),
        .w_addr_o      (fw_w_addr),
        .g_wptr_o      (fw_g_wptr),
        .full_o        (full),
        .overflow_o    (overflow)
    );

    r_ptr_handler #(
        .ADDR_WIDTH (ADDR_WIDTH),
        .PTR_WIDTH  (PTR_WIDTH)
    ) u_r_ptr_handler (
        .r_clk_i       (fr_clk),
        .r_rst_n_i     (r_res),
        .r_en_i        (r_en),
        .sync_g_wptr_i (fr_sync_g_wptr),
        .r_fire_o      (fr_r_fire),
        .r_addr_o      (fr_r_addr),
        .g_rptr_o      (fr_g_rptr),
        .empty_o       (empty),
        .underflow_o   (underflow)
    );

    fifo_mem #(
        .DATA_WIDTH (DATA_WIDTH),
        .ADDR_WIDTH (ADDR_WIDTH),
        .DEPTH      (DEPTH)
    ) u_fifo_mem (
        .w_clk_i   (fw_clk),
        .w_rst_n_i (w_res),
        .w_en_i    (fw_w_fire),
        .w_addr_i  (fw_w_addr),
        .w_data_i  (din),
        .r_clk_i   (fr_clk),
        .r_rst_n_i (r_res),
        .r_en_i    (fr_r_fire),
        .r_addr_i  (fr_r_addr),
        .r_data_o  (dout)
    );

endmodule

`default_nettype wire
