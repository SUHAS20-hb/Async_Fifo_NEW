// =============================================================================
// File    : top.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Top testbench harness: clocks, resets, interfaces, DUT, SVA bind,
//           config_db interface setup, wave dumping, and UVM run_test().
// =============================================================================

`timescale 1ns/1ps

module top;

    import uvm_pkg::*;
    import fifo_test_pkg::*;
    `include "uvm_macros.svh"
    `include "tb_defs.sv"

    logic fw_clk;
    logic fr_clk;
    logic w_res;
    logic r_res;

    real w_half_ns = 5.0; // Default 100 MHz write clock
    real r_half_ns = 8.5; // Default ~58.8 MHz read clock
    real r_skew_ns = 2.0; // Phase offset so edges are asynchronous

    //--------------------------------------------------------------------------
    // Runtime clock profile selection (+CLK_MODE=fast_wr | slow_rd | equal)
    //--------------------------------------------------------------------------
    initial begin
        string clk_mode_str;
        if ($value$plusargs("CLK_MODE=%s", clk_mode_str)) begin
            if (clk_mode_str == "slow_rd") begin
                // slow_rd label maps to slow write / fast read regime (C-09)
                w_half_ns = 11.5;
                r_half_ns = 5.0;
                r_skew_ns = 3.0;
            end else if (clk_mode_str == "equal") begin
                w_half_ns = 5.0;
                r_half_ns = 5.0;
                r_skew_ns = 2.3;
            end
        end
    end

    //--------------------------------------------------------------------------
    // Asynchronous clock generators & simultaneous startup / mid-run resets
    //--------------------------------------------------------------------------
    initial begin
        fw_clk = 1'b0;
        #0.1;
        forever #(w_half_ns) fw_clk = ~fw_clk;
    end

    initial begin
        fr_clk = 1'b0;
        #(r_skew_ns);
        forever #(r_half_ns) fr_clk = ~fr_clk;
    end

    initial begin
        uvm_event mid_rst_req;
        uvm_event mid_rst_done;

        w_res = 1'b0;
        r_res = 1'b0;
        #100ns;
        w_res = 1'b1;
        r_res = 1'b1;

        mid_rst_req  = uvm_event_pool::get_global_pool().get("MID_RESET_REQ");
        mid_rst_done = uvm_event_pool::get_global_pool().get("MID_RESET_DONE");
        forever begin
            mid_rst_req.wait_trigger();
            #20ns;
            w_res = 1'b0;
            r_res = 1'b0;
            #100ns;
            w_res = 1'b1;
            r_res = 1'b1;
            #20ns;
            mid_rst_done.trigger();
        end
    end

    //--------------------------------------------------------------------------
    // Interfaces, frozen RTL DUT, and read-only SVA bind
    //--------------------------------------------------------------------------
    fifo_wr_if #(.DATA_W(`FIFO_DATA_W)) wr_if (
        .fw_clk (fw_clk),
        .w_res  (w_res)
    );

    fifo_rd_if #(.DATA_W(`FIFO_DATA_W)) rd_if (
        .fr_clk (fr_clk),
        .r_res  (r_res)
    );

    async_fifo #(
        .DATA_WIDTH (`FIFO_DATA_W),
        .ADDR_WIDTH (`FIFO_ADDR_W)
    ) dut (
        .fw_clk    (fw_clk),
        .fr_clk    (fr_clk),
        .w_res     (w_res),
        .r_res     (r_res),
        .w_en      (wr_if.w_en),
        .r_en      (rd_if.r_en),
        .din       (wr_if.din),
        .full      (wr_if.full),
        .empty     (rd_if.empty),
        .overflow  (wr_if.overflow),
        .underflow (rd_if.underflow),
        .dout      (rd_if.dout)
    );

    bind async_fifo fifo_sva #(
        .DATA_WIDTH (DATA_WIDTH),
        .ADDR_WIDTH (ADDR_WIDTH)
    ) u_fifo_sva (
        .fw_clk         (fw_clk),
        .fr_clk         (fr_clk),
        .w_res          (w_res),
        .r_res          (r_res),
        .w_en           (w_en),
        .r_en           (r_en),
        .full           (full),
        .empty          (empty),
        .fw_g_wptr      (fw_g_wptr),
        .fr_g_rptr      (fr_g_rptr),
        .fw_sync_g_rptr (fw_sync_g_rptr),
        .fr_sync_g_wptr (fr_sync_g_wptr)
    );

    //--------------------------------------------------------------------------
    // Waveform dumping (full $dumpvars(0); avoids VCS Warning-[INTFDV])
    //--------------------------------------------------------------------------
    initial begin
        string wave_file;
`ifdef VCS
        if ($test$plusargs("DUMP_FSDB")) begin
            if (!$value$plusargs("fsdbfile+%s", wave_file)) begin
                wave_file = "waves/fifo_wave.fsdb";
            end
            $fsdbDumpfile(wave_file);
            $fsdbDumpvars(0, top);
        end
`endif
        if ($test$plusargs("DUMP_VCD")) begin
            if (!$value$plusargs("vcdfile+%s", wave_file)) begin
                wave_file = "waves/fifo_wave.vcd";
            end
            $dumpfile(wave_file);
            $dumpvars(0);
        end
    end

    //--------------------------------------------------------------------------
    // Register virtual interfaces and launch UVM
    //--------------------------------------------------------------------------
    initial begin
        uvm_config_db#(virtual fifo_wr_if)::set(null, "*", "fifo_wr_vif_0", wr_if);
        uvm_config_db#(virtual fifo_rd_if)::set(null, "*", "fifo_rd_vif_0", rd_if);
        run_test();
    end

endmodule : top
