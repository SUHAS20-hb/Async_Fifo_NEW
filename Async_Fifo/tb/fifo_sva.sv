//------------------------------------------------------------------------------
// File        : tb/fifo_sva.sv
// Description : SystemVerilog Assertions (SVA) module bound to async_fifo.
//               Implements A-01 through A-09 from docs/vplan.md. Every assert
//               property is paired with a cover property to prove non-vacuity.
//------------------------------------------------------------------------------
module fifo_sva #(
    parameter int DATA_WIDTH = 8,
    parameter int ADDR_WIDTH = 7
) (
    input logic                  fw_clk,
    input logic                  fr_clk,
    input logic                  w_res,
    input logic                  r_res,
    input logic                  w_en,
    input logic                  r_en,
    input logic [DATA_WIDTH-1:0] din,
    input logic                  full,
    input logic                  empty,
    input logic [DATA_WIDTH-1:0] dout,
    // White-box internal pointers declared inside async_fifo
    input logic [ADDR_WIDTH:0]   b_wptr,
    input logic [ADDR_WIDTH:0]   g_wptr,
    input logic [ADDR_WIDTH:0]   b_rptr,
    input logic [ADDR_WIDTH:0]   g_rptr
);

    localparam int PTR_WIDTH = ADDR_WIDTH + 1;
    localparam int DEPTH     = (1 << ADDR_WIDTH);

    // Guard $past() checks against t=0 startup unknowns on the very first
    // rising clock edge after each domain releases reset.
    logic w_past_valid;
    logic r_past_valid;

    always @(posedge fw_clk or negedge w_res) begin
        if (!w_res) w_past_valid <= 1'b0;
        else        w_past_valid <= 1'b1;
    end

    always @(posedge fr_clk or negedge r_res) begin
        if (!r_res) r_past_valid <= 1'b0;
        else        r_past_valid <= 1'b1;
    end

    // Compute modulo occupancy in PTR_WIDTH bits before comparing against DEPTH,
    // avoiding 32-bit sign/zero-extension glitches when pointers wrap 2*DEPTH.
    wire [PTR_WIDTH-1:0] occ_diff = b_wptr - b_rptr;

    // -------------------------------------------------------------------------
    // A-01: Reset outputs (full==0 on !w_res; empty==1 and dout==0 on !r_res)
    // -------------------------------------------------------------------------
    property p_w_reset_val;
        @(posedge fw_clk) (!w_res) ##1 (!w_res) |-> (full === 1'b0);
    endproperty
    a_w_reset_val: assert property (p_w_reset_val)
        else $error("A-01 FAIL [fw_clk]: full=%0b during active w_res=0", full);
    c_w_reset_rel: cover property (@(posedge fw_clk) !w_res ##1 w_res);

    property p_r_reset_val;
        @(posedge fr_clk) (!r_res) ##1 (!r_res) |-> (empty === 1'b1 && dout === {DATA_WIDTH{1'b0}});
    endproperty
    a_r_reset_val: assert property (p_r_reset_val)
        else $error("A-01 FAIL [fr_clk]: empty=%0b dout=0x%0h during r_res=0", empty, dout);
    c_r_reset_rel: cover property (@(posedge fr_clk) !r_res ##1 r_res);

    // -------------------------------------------------------------------------
    // A-02: No X/Z unknowns on DUT outputs out of reset
    // -------------------------------------------------------------------------
    property p_w_no_xz;
        @(posedge fw_clk) disable iff (!w_res)
        w_past_valid |-> !$isunknown(full);
    endproperty
    a_w_no_xz: assert property (p_w_no_xz)
        else $error("A-02 FAIL [fw_clk]: full is X/Z out of reset");
    c_w_no_xz: cover property (@(posedge fw_clk) disable iff (!w_res) w_past_valid && !$isunknown(full));

    property p_r_no_xz;
        @(posedge fr_clk) disable iff (!r_res)
        r_past_valid |-> !$isunknown({empty, dout});
    endproperty
    a_r_no_xz: assert property (p_r_no_xz)
        else $error("A-02 FAIL [fr_clk]: empty=%0b or dout=0x%0h contains X/Z", empty, dout);
    c_r_no_xz: cover property (@(posedge fr_clk) disable iff (!r_res) r_past_valid && !$isunknown({empty, dout}));

    // -------------------------------------------------------------------------
    // A-03: Write pointers freeze when w_en && full
    // -------------------------------------------------------------------------
    property p_full_wr_freeze;
        @(posedge fw_clk) disable iff (!w_res)
        (w_en && full) |=> ($stable(b_wptr) && $stable(g_wptr));
    endproperty
    a_full_wr_freeze: assert property (p_full_wr_freeze)
        else $error("A-03 FAIL [fw_clk]: write pointer moved while full==1");
    c_full_wr_freeze: cover property (@(posedge fw_clk) disable iff (!w_res) (w_en && full));

    // -------------------------------------------------------------------------
    // A-04: Read pointers and dout freeze when r_en && empty
    // -------------------------------------------------------------------------
    property p_empty_rd_freeze;
        @(posedge fr_clk) disable iff (!r_res)
        (r_en && empty) |=> ($stable(b_rptr) && $stable(g_rptr) && $stable(dout));
    endproperty
    a_empty_rd_freeze: assert property (p_empty_rd_freeze)
        else $error("A-04 FAIL [fr_clk]: read pointer or dout changed while empty==1");
    c_empty_rd_freeze: cover property (@(posedge fr_clk) disable iff (!r_res) (r_en && empty));

    // -------------------------------------------------------------------------
    // A-05: dout holds steady whenever no read is accepted
    // -------------------------------------------------------------------------
    property p_dout_hold;
        @(posedge fr_clk) disable iff (!r_res)
        !(r_en && !empty) |=> $stable(dout);
    endproperty
    a_dout_hold: assert property (p_dout_hold)
        else $error("A-05 FAIL [fr_clk]: dout changed when no read was accepted");
    c_dout_idle_hold: cover property (@(posedge fr_clk) disable iff (!r_res) (!r_en && !empty));

    // -------------------------------------------------------------------------
    // A-06: Gray pointers change at most 1 bit per cycle (safe 2-FF CDC)
    // -------------------------------------------------------------------------
    property p_gwptr_gray_step;
        @(posedge fw_clk) disable iff (!w_res)
        w_past_valid |-> $onehot0(g_wptr ^ $past(g_wptr));
    endproperty
    a_gwptr_gray_step: assert property (p_gwptr_gray_step)
        else $error("A-06 FAIL [fw_clk]: g_wptr flipped >1 bit (%0b -> %0b)", $past(g_wptr), g_wptr);
    c_gwptr_gray_step: cover property (
        @(posedge fw_clk) disable iff (!w_res)
        w_past_valid && (g_wptr != $past(g_wptr)) && $onehot0(g_wptr ^ $past(g_wptr))
    );

    property p_grptr_gray_step;
        @(posedge fr_clk) disable iff (!r_res)
        r_past_valid |-> $onehot0(g_rptr ^ $past(g_rptr));
    endproperty
    a_grptr_gray_step: assert property (p_grptr_gray_step)
        else $error("A-06 FAIL [fr_clk]: g_rptr flipped >1 bit (%0b -> %0b)", $past(g_rptr), g_rptr);
    c_grptr_gray_step: cover property (
        @(posedge fr_clk) disable iff (!r_res)
        r_past_valid && (g_rptr != $past(g_rptr)) && $onehot0(g_rptr ^ $past(g_rptr))
    );

    // -------------------------------------------------------------------------
    // A-07: Accepted write increments b_wptr by 1 (modulo 2*DEPTH)
    // -------------------------------------------------------------------------
    property p_bwptr_inc;
        @(posedge fw_clk) disable iff (!w_res)
        (w_en && !full) |=> (b_wptr == ($past(b_wptr) + {{(PTR_WIDTH-1){1'b0}}, 1'b1}));
    endproperty
    a_bwptr_inc: assert property (p_bwptr_inc)
        else $error("A-07 FAIL [fw_clk]: b_wptr failed to increment by 1 on accepted write");
    c_bwptr_inc: cover property (@(posedge fw_clk) disable iff (!w_res) (w_en && !full));
    c_bwptr_half_wrap: cover property (
        @(posedge fw_clk) disable iff (!w_res)
        (b_wptr == (DEPTH - 1) && w_en && !full) ##1 (b_wptr == DEPTH)
    );
    c_bwptr_full_wrap: cover property (
        @(posedge fw_clk) disable iff (!w_res)
        (b_wptr == {PTR_WIDTH{1'b1}} && w_en && !full) ##1 (b_wptr == '0)
    );

    // -------------------------------------------------------------------------
    // A-08: Accepted read increments b_rptr by 1 (modulo 2*DEPTH)
    // -------------------------------------------------------------------------
    property p_brptr_inc;
        @(posedge fr_clk) disable iff (!r_res)
        (r_en && !empty) |=> (b_rptr == ($past(b_rptr) + {{(PTR_WIDTH-1){1'b0}}, 1'b1}));
    endproperty
    a_brptr_inc: assert property (p_brptr_inc)
        else $error("A-08 FAIL [fr_clk]: b_rptr failed to increment by 1 on accepted read");
    c_brptr_inc: cover property (@(posedge fr_clk) disable iff (!r_res) (r_en && !empty));
    c_brptr_half_wrap: cover property (
        @(posedge fr_clk) disable iff (!r_res)
        (b_rptr == (DEPTH - 1) && r_en && !empty) ##1 (b_rptr == DEPTH)
    );
    c_brptr_full_wrap: cover property (
        @(posedge fr_clk) disable iff (!r_res)
        (b_rptr == {PTR_WIDTH{1'b1}} && r_en && !empty) ##1 (b_rptr == '0)
    );

    // -------------------------------------------------------------------------
    // A-09: True pointer occupancy stays within [0, DEPTH] across both clocks
    // -------------------------------------------------------------------------
    property p_occ_bounds_w;
        @(posedge fw_clk) disable iff (!w_res || !r_res)
        (occ_diff <= DEPTH);
    endproperty
    a_occ_bounds_w: assert property (p_occ_bounds_w)
        else $error("A-09 FAIL [fw_clk]: pointer occupancy %0d exceeded DEPTH=%0d", occ_diff, DEPTH);

    property p_occ_bounds_r;
        @(posedge fr_clk) disable iff (!w_res || !r_res)
        (occ_diff <= DEPTH);
    endproperty
    a_occ_bounds_r: assert property (p_occ_bounds_r)
        else $error("A-09 FAIL [fr_clk]: pointer occupancy %0d exceeded DEPTH=%0d", occ_diff, DEPTH);

    c_sim_rw_mid: cover property (
        @(posedge fw_clk) disable iff (!w_res || !r_res)
        (w_en && !full && r_en && !empty && (occ_diff > 0) && (occ_diff < DEPTH))
    );

endmodule : fifo_sva
