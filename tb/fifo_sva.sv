// =============================================================================
// File    : fifo_sva.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Read-only SVA bind module checking cross-domain & Gray properties
//           (V-plan A-10, A-11, A-12) without touching frozen rtl/*.v.
// =============================================================================

`timescale 1ns/1ps

module fifo_sva #(
    parameter int DATA_WIDTH = 8,
    parameter int ADDR_WIDTH = 7,
    parameter int PTR_WIDTH  = ADDR_WIDTH + 1
)(
    input logic                 fw_clk,
    input logic                 fr_clk,
    input logic                 w_res,
    input logic                 r_res,
    input logic                 w_en,
    input logic                 r_en,
    input logic                 full,
    input logic                 empty,
    input logic [PTR_WIDTH-1:0] fw_g_wptr,
    input logic [PTR_WIDTH-1:0] fr_g_rptr,
    input logic [PTR_WIDTH-1:0] fw_sync_g_rptr,
    input logic [PTR_WIDTH-1:0] fr_sync_g_wptr
);

    // Track 1st active edge post-reset so $past() never inspects reset/startup values.
    logic w_past_valid;
    logic r_past_valid;

    always @(posedge fw_clk or negedge w_res) begin
        if (!w_res) begin
            w_past_valid <= 1'b0;
        end else begin
            w_past_valid <= 1'b1;
        end
    end

    always @(posedge fr_clk or negedge r_res) begin
        if (!r_res) begin
            r_past_valid <= 1'b0;
        end else begin
            r_past_valid <= 1'b1;
        end
    end

    //--------------------------------------------------------------------------
    // A-10 (F-05): FIFO can never be simultaneously full and empty after reset.
    //--------------------------------------------------------------------------
    a_no_full_and_empty_w : assert property (
        @(posedge fw_clk) disable iff (!w_res || !r_res) !(full && empty)
    ) else $error("[SVA_DUT] A-10: full && empty simultaneous on fw_clk at t=%0t", $time);

    a_no_full_and_empty_r : assert property (
        @(posedge fr_clk) disable iff (!w_res || !r_res) !(full && empty)
    ) else $error("[SVA_DUT] A-10: full && empty simultaneous on fr_clk at t=%0t", $time);

    c_sim_rw_mid : cover property (
        @(posedge fw_clk) disable iff (!w_res || !r_res) (w_en && !full && !empty)
    );

    //--------------------------------------------------------------------------
    // A-11 (F-06, F-07): Source Gray pointers toggle at most 1 bit per step.
    //--------------------------------------------------------------------------
    a_gray_wr_1bit : assert property (
        @(posedge fw_clk) disable iff (!w_res)
        w_past_valid |-> $onehot0(fw_g_wptr ^ $past(fw_g_wptr))
    ) else $error("[SVA_DUT] A-11: fw_g_wptr changed >1 bit in one cycle at t=%0t", $time);

    c_gray_wr_wrap : cover property (
        @(posedge fw_clk) disable iff (!w_res)
        (w_past_valid && (fw_g_wptr[PTR_WIDTH-1] != $past(fw_g_wptr[PTR_WIDTH-1])))
    );

    a_gray_rd_1bit : assert property (
        @(posedge fr_clk) disable iff (!r_res)
        r_past_valid |-> $onehot0(fr_g_rptr ^ $past(fr_g_rptr))
    ) else $error("[SVA_DUT] A-11: fr_g_rptr changed >1 bit in one cycle at t=%0t", $time);

    c_gray_rd_wrap : cover property (
        @(posedge fr_clk) disable iff (!r_res)
        (r_past_valid && (fr_g_rptr[PTR_WIDTH-1] != $past(fr_g_rptr[PTR_WIDTH-1])))
    );

    //--------------------------------------------------------------------------
    // A-12 (F-07): Synchronized Gray pointers stay 2-state known; CDC release witnessed.
    //--------------------------------------------------------------------------
    a_cdc_w2r_known : assert property (
        @(posedge fr_clk) disable iff (!r_res || !w_res) !$isunknown(fr_sync_g_wptr)
    ) else $error("[SVA_DUT] A-12: fr_sync_g_wptr unknown at t=%0t", $time);

    a_cdc_r2w_known : assert property (
        @(posedge fw_clk) disable iff (!w_res || !r_res) !$isunknown(fw_sync_g_rptr)
    ) else $error("[SVA_DUT] A-12: fw_sync_g_rptr unknown at t=%0t", $time);

    c_cdc_empty_release : cover property (
        @(posedge fr_clk) disable iff (!r_res || !w_res) $fell(empty)
    );

    c_cdc_full_release : cover property (
        @(posedge fw_clk) disable iff (!w_res || !r_res) $fell(full)
    );

endmodule : fifo_sva
