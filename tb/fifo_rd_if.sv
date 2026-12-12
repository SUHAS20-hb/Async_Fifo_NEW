// =============================================================================
// File    : fifo_rd_if.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Read-domain DUT interface with clocking blocks and modports.
//           (SVA assertions A-02, A-03, A-06, A-07, A-08 added in Step 6.)
// =============================================================================

`timescale 1ns/1ps

interface fifo_rd_if #(
    parameter int DATA_W = 8
)(
    input logic fr_clk,
    input logic r_res
);

    logic              r_en;
    logic              empty;
    logic              underflow;
    logic [DATA_W-1:0] dout;

    // Driver drives read requests 1ns after posedge fr_clk for clean DUT setup.
    clocking drv_cb @(posedge fr_clk);
        default input #1 output #1;
        output r_en;
        input  empty, underflow, dout;
    endclocking : drv_cb

    // Pre-edge capture of request/empty paired with post_cb for 1-cycle registered dout & underflow.
    clocking mon_cb @(posedge fr_clk);
        default input #1 output #1;
        input r_en, empty;
    endclocking : mon_cb

    clocking post_cb @(negedge fr_clk);
        default input #1 output #1;
        input underflow, dout, empty;
    endclocking : post_cb

    modport RD_DRV_MP (clocking drv_cb, input fr_clk, input r_res);
    modport RD_MON_MP (clocking mon_cb, clocking post_cb, input fr_clk, input r_res);
    modport RD_DUT_MP (input fr_clk, input r_res, input r_en, output empty, output underflow, output dout);

    //--------------------------------------------------------------------------
    // Step 6: Protocol SVA assertions with paired covers (A-02, A-03, A-06, A-07, A-08)
    //--------------------------------------------------------------------------
    // A-02 (F-01): Read outputs held at reset values while r_res == 0.
    property p_r_rst_vals;
        @(posedge fr_clk) (!r_res) |-> (empty && !underflow && (dout === '0));
    endproperty
    a_r_rst_vals : assert property (p_r_rst_vals)
        else $error("[SVA_RD] A-02: Reset mismatch during !r_res at t=%0t", $time);
    c_r_rst_vals : cover property (p_r_rst_vals);

    // A-03 (F-01, F-02): Read outputs never X/Z after reset release.
    property p_rd_no_xz;
        @(posedge fr_clk) disable iff (!r_res)
        r_res |-> (!$isunknown(empty) && !$isunknown(underflow) && !$isunknown(dout));
    endproperty
    a_rd_no_xz : assert property (p_rd_no_xz)
        else $error("[SVA_RD] A-03: Unknown empty/underflow/dout after reset at t=%0t", $time);
    c_rd_no_xz : cover property (p_rd_no_xz);

    // A-06 (F-04): Illegal read while empty asserts underflow for 1 cycle on next fr_clk.
    property p_udf_assert;
        @(posedge fr_clk) disable iff (!r_res)
        (r_en && empty) |=> underflow;
    endproperty
    a_udf_assert : assert property (p_udf_assert)
        else $error("[SVA_RD] A-06: underflow failed to assert after r_en && empty at t=%0t", $time);
    c_udf_assert : cover property (@(posedge fr_clk) disable iff (!r_res) (r_en && empty) ##1 underflow);

    // A-07 (F-04): Absence of r_en && empty clears underflow on next fr_clk (1-cycle pulse).
    property p_udf_clear;
        @(posedge fr_clk) disable iff (!r_res)
        !(r_en && empty) |=> !underflow;
    endproperty
    a_udf_clear : assert property (p_udf_clear)
        else $error("[SVA_RD] A-07: underflow failed to clear when !(r_en && empty) at t=%0t", $time);
    c_udf_clear : cover property (@(posedge fr_clk) disable iff (!r_res) (underflow && !(r_en && empty)) ##1 !underflow);

    // A-08 (F-02, F-04): Registered dout holds previous value when not performing valid read.
    property p_dout_hold;
        @(posedge fr_clk) disable iff (!r_res)
        (r_res && (!r_en || empty)) |=> $stable(dout);
    endproperty
    a_dout_hold : assert property (p_dout_hold)
        else $error("[SVA_RD] A-08: dout changed while idle/underflow at t=%0t", $time);
    c_dout_hold : cover property (@(posedge fr_clk) disable iff (!r_res) (r_res && (!r_en || empty) && (dout !== '0)) ##1 $stable(dout));

endinterface : fifo_rd_if
