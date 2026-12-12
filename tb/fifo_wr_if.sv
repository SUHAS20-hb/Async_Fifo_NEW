// =============================================================================
// File    : fifo_wr_if.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Write-domain DUT interface with clocking blocks and modports.
//           (SVA assertions A-01, A-03, A-04, A-05, A-09 added in Step 6.)
// =============================================================================

`timescale 1ns/1ps

interface fifo_wr_if #(
    parameter int DATA_W = 8
)(
    input logic fw_clk,
    input logic w_res
);

    logic              w_en;
    logic [DATA_W-1:0] din;
    logic              full;
    logic              overflow;

    // Driver drives stimulus 1ns after posedge fw_clk for clean DUT setup.
    clocking drv_cb @(posedge fw_clk);
        default input #1 output #1;
        output w_en, din;
        input  full, overflow;
    endclocking : drv_cb

    // Pre-edge capture of request/full state paired with post_cb for registered overflow.
    clocking mon_cb @(posedge fw_clk);
        default input #1 output #1;
        input w_en, din, full;
    endclocking : mon_cb

    clocking post_cb @(negedge fw_clk);
        default input #1 output #1;
        input overflow, full;
    endclocking : post_cb

    modport WR_DRV_MP (clocking drv_cb, input fw_clk, input w_res);
    modport WR_MON_MP (clocking mon_cb, clocking post_cb, input fw_clk, input w_res);
    modport WR_DUT_MP (input fw_clk, input w_res, input w_en, input din, output full, output overflow);

    //--------------------------------------------------------------------------
    // Step 6: Protocol SVA assertions with paired covers (A-01, A-03, A-04, A-05, A-09)
    //--------------------------------------------------------------------------
    // A-01 (F-01): Write outputs held at reset values while w_res == 0.
    property p_w_rst_vals;
        @(posedge fw_clk) (!w_res) |-> (!full && !overflow);
    endproperty
    a_w_rst_vals : assert property (p_w_rst_vals)
        else $error("[SVA_WR] A-01: full or overflow non-zero during !w_res at t=%0t", $time);
    c_w_rst_vals : cover property (p_w_rst_vals);

    // A-03 (F-01, F-02): Write outputs never X/Z after reset release.
    property p_wr_no_xz;
        @(posedge fw_clk) disable iff (!w_res)
        w_res |-> (!$isunknown(full) && !$isunknown(overflow));
    endproperty
    a_wr_no_xz : assert property (p_wr_no_xz)
        else $error("[SVA_WR] A-03: Unknown full/overflow after reset at t=%0t", $time);
    c_wr_no_xz : cover property (p_wr_no_xz);

    // A-04 (F-03): Illegal write while full asserts overflow for 1 cycle on next fw_clk.
    property p_ovf_assert;
        @(posedge fw_clk) disable iff (!w_res)
        (w_en && full) |=> overflow;
    endproperty
    a_ovf_assert : assert property (p_ovf_assert)
        else $error("[SVA_WR] A-04: overflow failed to assert after w_en && full at t=%0t", $time);
    c_ovf_assert : cover property (@(posedge fw_clk) disable iff (!w_res) (w_en && full) ##1 overflow);

    // A-05 (F-03): Absence of w_en && full clears overflow on next fw_clk (1-cycle pulse).
    property p_ovf_clear;
        @(posedge fw_clk) disable iff (!w_res)
        !(w_en && full) |=> !overflow;
    endproperty
    a_ovf_clear : assert property (p_ovf_clear)
        else $error("[SVA_WR] A-05: overflow failed to clear when !(w_en && full) at t=%0t", $time);
    c_ovf_clear : cover property (@(posedge fw_clk) disable iff (!w_res) (overflow && !(w_en && full)) ##1 !overflow);

    // A-09 (F-02, F-03): Write inputs are known 2-state values after reset.
    property p_w_inputs_known;
        @(posedge fw_clk) disable iff (!w_res)
        w_res |-> (!$isunknown(w_en) && (!w_en || !$isunknown(din)));
    endproperty
    a_w_inputs_known : assert property (p_w_inputs_known)
        else $error("[SVA_WR] A-09: Unknown w_en or din after reset at t=%0t", $time);
    c_w_accept_seen  : cover property (@(posedge fw_clk) disable iff (!w_res) (w_en && !full));

endinterface : fifo_wr_if
