// =============================================================================
// File    : tb_sanity_async_fifo.v
// Project : Async FIFO (Verilog-2001 DESIGN Stage D5 Sanity Testbench)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Self-checking sanity testbench verifying reset, single transfer,
//           back-to-back async R/W, full/overflow & empty/underflow
//           backpressure, and >256-entry pointer wrap-around.
// =============================================================================

`timescale 1ns/1ps
`default_nettype none

module tb_sanity_async_fifo;

    localparam DATA_WIDTH = 8;
    localparam ADDR_WIDTH = 7;
    localparam DEPTH      = (1 << ADDR_WIDTH);
    localparam PTR_WIDTH  = ADDR_WIDTH + 1;

    // Clocks: 100 MHz write (10 ns), ~58.8 MHz read (17 ns)
    reg fw_clk;
    reg fr_clk;
    reg w_res;
    reg r_res;
    reg w_en;
    reg r_en;
    reg [DATA_WIDTH-1:0] din;

    wire                  full;
    wire                  empty;
    wire                  overflow;
    wire                  underflow;
    wire [DATA_WIDTH-1:0] dout;

    // Golden FIFO queue and checker state
    reg [DATA_WIDTH-1:0] exp_q [0:2047];
    integer exp_tail;
    integer exp_head;

    integer wr_ok_cnt;
    integer rd_ok_cnt;
    integer ovf_cnt;
    integer udf_cnt;
    integer err_cnt;

    reg                  wr_chk_pending_ovf;
    reg                  rd_chk_valid;
    reg                  rd_chk_pending_udf;
    reg [DATA_WIDTH-1:0] rd_chk_exp_data;
    reg [DATA_WIDTH-1:0] prev_dout;

    reg [PTR_WIDTH-1:0]  prev_g_wptr;
    reg [PTR_WIDTH-1:0]  prev_g_rptr;
    reg [PTR_WIDTH-1:0]  gw_diff;
    reg [PTR_WIDTH-1:0]  gr_diff;

    integer i;
    integer wait_cyc;
    reg     wr_done;

    initial begin
        #500000;
        $display("[TB_ERR] GLOBAL TIMEOUT at t=%0t (exp_head=%0d exp_tail=%0d)", $time, exp_head, exp_tail);
        err_cnt = err_cnt + 1;
        $display("SANITY RESULT: FAIL");
        $finish;
    end

    async_fifo #(
        .DATA_WIDTH (DATA_WIDTH),
        .ADDR_WIDTH (ADDR_WIDTH)
    ) dut (
        .fw_clk    (fw_clk),
        .fr_clk    (fr_clk),
        .w_res     (w_res),
        .r_res     (r_res),
        .w_en      (w_en),
        .r_en      (r_en),
        .din       (din),
        .full      (full),
        .empty     (empty),
        .overflow  (overflow),
        .underflow (underflow),
        .dout      (dout)
    );

    // Asynchronous free-running clocks
    initial begin
        fw_clk = 1'b0;
        forever #5.0 fw_clk = ~fw_clk;
    end

    initial begin
        fr_clk = 1'b0;
        #2.0; // Initial phase offset between domains
        forever #8.5 fr_clk = ~fr_clk;
    end

    // -------------------------------------------------------------------------
    // Write-domain monitor & checkers (sample expectation at posedge, verify @negedge)
    // -------------------------------------------------------------------------
    always @(posedge fw_clk or negedge w_res) begin
        if (!w_res) begin
            wr_chk_pending_ovf <= 1'b0;
            prev_g_wptr        <= {PTR_WIDTH{1'b0}};
        end else begin
            if (r_res && full && empty) begin
                $display("[TB_ERR] t=%0t full && empty both 1 (fw_clk)", $time);
                err_cnt = err_cnt + 1;
            end
            if (w_en && !full) begin
                exp_q[exp_tail] = din;
                exp_tail        = exp_tail + 1;
                wr_ok_cnt       = wr_ok_cnt + 1;
            end
            wr_chk_pending_ovf <= (w_en && full);
        end
    end

    always @(negedge fw_clk) begin
        if (w_res) begin
            if (overflow !== wr_chk_pending_ovf) begin
                $display("[TB_ERR] t=%0t overflow=%b expected=%b", $time, overflow, wr_chk_pending_ovf);
                err_cnt = err_cnt + 1;
            end
            if (overflow) begin
                ovf_cnt = ovf_cnt + 1;
            end
            if (dut.fw_g_wptr !== prev_g_wptr) begin
                gw_diff = dut.fw_g_wptr ^ prev_g_wptr;
                if ((gw_diff == {PTR_WIDTH{1'b0}}) ||
                    ((gw_diff & (gw_diff - {{(PTR_WIDTH-1){1'b0}}, 1'b1})) != {PTR_WIDTH{1'b0}})) begin
                    $display("[TB_ERR] t=%0t non-Gray g_wptr step: %b -> %b", $time, prev_g_wptr, dut.fw_g_wptr);
                    err_cnt = err_cnt + 1;
                end
                prev_g_wptr = dut.fw_g_wptr;
            end
        end
    end

    // -------------------------------------------------------------------------
    // Read-domain monitor & checkers (sample expectation at posedge, verify @negedge)
    // -------------------------------------------------------------------------
    always @(posedge fr_clk or negedge r_res) begin
        if (!r_res) begin
            rd_chk_valid       <= 1'b0;
            rd_chk_pending_udf <= 1'b0;
            rd_chk_exp_data    <= {DATA_WIDTH{1'b0}};
            prev_dout          <= {DATA_WIDTH{1'b0}};
            prev_g_rptr        <= {PTR_WIDTH{1'b0}};
        end else begin
            if (w_res && full && empty) begin
                $display("[TB_ERR] t=%0t full && empty both 1 (fr_clk)", $time);
                err_cnt = err_cnt + 1;
            end
            if (r_en && !empty) begin
                if (exp_head >= exp_tail) begin
                    $display("[TB_ERR] t=%0t DUT allowed read when golden queue empty!", $time);
                    err_cnt = err_cnt + 1;
                    rd_chk_valid <= 1'b0;
                end else begin
                    rd_chk_valid    <= 1'b1;
                    rd_chk_exp_data <= exp_q[exp_head];
                    exp_head         = exp_head + 1;
                    rd_ok_cnt        = rd_ok_cnt + 1;
                end
            end else begin
                rd_chk_valid <= 1'b0;
            end
            rd_chk_pending_udf <= (r_en && empty);
        end
    end

    always @(negedge fr_clk) begin
        if (r_res) begin
            if (underflow !== rd_chk_pending_udf) begin
                $display("[TB_ERR] t=%0t underflow=%b expected=%b", $time, underflow, rd_chk_pending_udf);
                err_cnt = err_cnt + 1;
            end
            if (underflow) begin
                udf_cnt = udf_cnt + 1;
            end
            if (rd_chk_valid) begin
                if (dout !== rd_chk_exp_data) begin
                    $display("[TB_ERR] t=%0t dout=0x%02h expected=0x%02h", $time, dout, rd_chk_exp_data);
                    err_cnt = err_cnt + 1;
                end
                prev_dout = rd_chk_exp_data;
            end else begin
                if (dout !== prev_dout) begin
                    $display("[TB_ERR] t=%0t dout=0x%02h changed while idle/underflow (expected hold 0x%02h)",
                             $time, dout, prev_dout);
                    err_cnt = err_cnt + 1;
                end
            end
            if (dut.fr_g_rptr !== prev_g_rptr) begin
                gr_diff = dut.fr_g_rptr ^ prev_g_rptr;
                if ((gr_diff == {PTR_WIDTH{1'b0}}) ||
                    ((gr_diff & (gr_diff - {{(PTR_WIDTH-1){1'b0}}, 1'b1})) != {PTR_WIDTH{1'b0}})) begin
                    $display("[TB_ERR] t=%0t non-Gray g_rptr step: %b -> %b", $time, prev_g_rptr, dut.fr_g_rptr);
                    err_cnt = err_cnt + 1;
                end
                prev_g_rptr = dut.fr_g_rptr;
            end
        end
    end

    // -------------------------------------------------------------------------
    // Helper tasks (drive on negedge so setup time to posedge is clean)
    // -------------------------------------------------------------------------
    task write_word;
        input [DATA_WIDTH-1:0] data_val;
        begin
            @(negedge fw_clk);
            w_en = 1'b1;
            din  = data_val;
            @(posedge fw_clk);
            @(negedge fw_clk);
            w_en = 1'b0;
        end
    endtask

    task read_word_pulse;
        begin
            @(negedge fr_clk);
            r_en = 1'b1;
            @(posedge fr_clk);
            @(negedge fr_clk);
            r_en = 1'b0;
        end
    endtask

    task wait_not_empty;
        begin
            wait_cyc = 0;
            while (empty && (wait_cyc < 20)) begin
                @(negedge fr_clk);
                wait_cyc = wait_cyc + 1;
            end
            if (empty) begin
                $display("[TB_ERR] t=%0t timeout waiting for empty==0", $time);
                err_cnt = err_cnt + 1;
            end
        end
    endtask

    task wait_empty;
        begin
            wait_cyc = 0;
            while (!empty && (wait_cyc < 250)) begin
                @(negedge fr_clk);
                wait_cyc = wait_cyc + 1;
            end
            if (!empty) begin
                $display("[TB_ERR] t=%0t timeout waiting for empty==1", $time);
                err_cnt = err_cnt + 1;
            end
        end
    endtask

    // -------------------------------------------------------------------------
    // Main 5-Scenario Sanity Sequence
    // -------------------------------------------------------------------------
    initial begin
        w_res     = 1'b0;
        r_res     = 1'b0;
        w_en      = 1'b0;
        r_en      = 1'b0;
        din       = {DATA_WIDTH{1'b0}};
        exp_tail  = 0;
        exp_head  = 0;
        wr_ok_cnt = 0;
        rd_ok_cnt = 0;
        ovf_cnt   = 0;
        udf_cnt   = 0;
        err_cnt   = 0;

        // ---------------------------------------------------------------------
        // Scenario 1: Reset values (CC-01)
        // ---------------------------------------------------------------------
        $display("[SCEN 1] Checking async reset values...");
        #90; // >= 5 cycles of slower 17ns read clock
        if (full !== 1'b0 || empty !== 1'b1 || overflow !== 1'b0 ||
            underflow !== 1'b0 || dout !== {DATA_WIDTH{1'b0}}) begin
            $display("[TB_ERR] Scenario 1 reset mismatch: full=%b empty=%b ovf=%b udf=%b dout=0x%02h",
                     full, empty, overflow, underflow, dout);
            err_cnt = err_cnt + 1;
        end

        @(negedge fw_clk);
        w_res = 1'b1;
        @(negedge fr_clk);
        r_res = 1'b1;
        repeat (3) @(negedge fr_clk);
        $display("[SCEN 1] PASS reset values & release");

        // ---------------------------------------------------------------------
        // Scenario 2: Empty underflow check + Single transaction (CC-03)
        // ---------------------------------------------------------------------
        $display("[SCEN 2] Checking underflow on empty & single write/read...");
        read_word_pulse(); // Empty read -> triggers 1-cycle underflow
        if (underflow !== 1'b1) begin
            $display("[TB_ERR] Expected underflow=1 after empty read");
            err_cnt = err_cnt + 1;
        end
        @(negedge fr_clk);
        if (underflow !== 1'b0) begin
            $display("[TB_ERR] Expected underflow to return to 0 on idle cycle");
            err_cnt = err_cnt + 1;
        end

        write_word(8'hA5);
        wait_not_empty();
        read_word_pulse();
        if (dout !== 8'hA5 || empty !== 1'b1) begin
            $display("[TB_ERR] Single TX mismatch: dout=0x%02h empty=%b", dout, empty);
            err_cnt = err_cnt + 1;
        end
        $display("[SCEN 2] PASS single TX (0xA5) & underflow pulse");

        // ---------------------------------------------------------------------
        // Scenario 3: Backpressure Fill-to-Full, Overflow, and Full Drain (CC-02)
        // ---------------------------------------------------------------------
        $display("[SCEN 3] Filling 128 words + 4 overflow writes, then draining...");
        for (i = 0; i < DEPTH; i = i + 1) begin
            @(negedge fw_clk);
            w_en = 1'b1;
            din  = i[DATA_WIDTH-1:0];
        end
        @(negedge fw_clk);
        w_en = 1'b0;
        if (full !== 1'b1) begin
            $display("[TB_ERR] Expected full=1 after writing DEPTH=%0d words", DEPTH);
            err_cnt = err_cnt + 1;
        end

        // Attempt 4 overflow writes while full
        for (i = 0; i < 4; i = i + 1) begin
            @(negedge fw_clk);
            w_en = 1'b1;
            din  = 8'hEE;
            @(negedge fw_clk); // After posedge, overflow must be 1
            if (overflow !== 1'b1) begin
                $display("[TB_ERR] Expected overflow=1 during full write attempt #%0d", i);
                err_cnt = err_cnt + 1;
            end
            w_en = 1'b0;
        end
        @(negedge fw_clk);
        if (overflow !== 1'b0) begin
            $display("[TB_ERR] Expected overflow=0 once w_en drops");
            err_cnt = err_cnt + 1;
        end

        // Drain all 128 words continuously
        while (exp_head < exp_tail) begin
            @(negedge fr_clk);
            if (!empty && (exp_head < exp_tail)) begin
                r_en = 1'b1;
            end else begin
                r_en = 1'b0;
            end
        end
        @(negedge fr_clk);
        r_en = 1'b0;
        wait_empty();
        $display("[SCEN 3] PASS fill-to-full, 4 overflow pulses, and clean drain");

        // ---------------------------------------------------------------------
        // Scenario 4: Back-to-back async streaming & simultaneous R/W (CC-05, CC-06)
        // ---------------------------------------------------------------------
        $display("[SCEN 4] Simultaneous async back-to-back write & read (150 words)...");
        // Preload 24 words so simultaneous R/W hits mid-occupancy
        for (i = 0; i < 24; i = i + 1) begin
            @(negedge fw_clk);
            w_en = 1'b1;
            din  = (8'h30 + i[DATA_WIDTH-1:0]);
        end
        @(negedge fw_clk);
        w_en = 1'b0;
        wait_not_empty();

        fork
            begin : WR_STREAM
                integer wi;
                for (wi = 0; wi < 126; wi = wi + 1) begin
                    @(negedge fw_clk);
                    while (full) begin
                        w_en = 1'b0;
                        @(negedge fw_clk);
                    end
                    w_en = 1'b1;
                    din  = (8'h50 + wi[DATA_WIDTH-1:0]);
                end
                @(negedge fw_clk);
                w_en = 1'b0;
            end
            begin : RD_STREAM
                integer ri;
                ri = 0;
                while (ri < 150) begin
                    @(negedge fr_clk);
                    if (!empty) begin
                        r_en = 1'b1;
                        ri   = ri + 1;
                    end else begin
                        r_en = 1'b0;
                    end
                end
                @(negedge fr_clk);
                r_en = 1'b0;
            end
        join
        wait_empty();
        $display("[SCEN 4] PASS simultaneous async streaming");

        // ---------------------------------------------------------------------
        // Scenario 5: Boundary pointer wrap-around (>256 transfers, CC-04)
        // ---------------------------------------------------------------------
        $display("[SCEN 5] Boundary pointer wrap-around (280 transfers across MSB wraps)...");
        wr_done = 1'b0;
        fork
            begin : WRAP_WR
                integer wi;
                for (wi = 0; wi < 280; wi = wi + 1) begin
                    @(negedge fw_clk);
                    while (full) begin
                        w_en = 1'b0;
                        @(negedge fw_clk);
                    end
                    w_en = 1'b1;
                    din  = (wi[DATA_WIDTH-1:0] ^ 8'h5A);
                end
                @(negedge fw_clk);
                w_en    = 1'b0;
                wr_done = 1'b1;
            end
            begin : WRAP_RD
                integer ri;
                integer rd_cyc;
                ri     = 0;
                rd_cyc = 0;
                while (ri < 280) begin
                    @(negedge fr_clk);
                    rd_cyc = rd_cyc + 1;
                    if (!empty && (wr_done || ((rd_cyc % 2) == 0))) begin
                        r_en = 1'b1;
                        ri   = ri + 1;
                    end else begin
                        r_en = 1'b0;
                    end
                end
                @(negedge fr_clk);
                r_en = 1'b0;
            end
        join
        wait_empty();
        $display("[SCEN 5] PASS boundary wrap-around");

        // ---------------------------------------------------------------------
        // Final Summary
        // ---------------------------------------------------------------------
        repeat (4) @(negedge fr_clk);
        if (exp_head !== exp_tail) begin
            $display("[TB_ERR] Scoreboard non-empty at finish: head=%0d tail=%0d", exp_head, exp_tail);
            err_cnt = err_cnt + 1;
        end
        if (ovf_cnt !== 4 || udf_cnt !== 1) begin
            $display("[TB_ERR] Unexpected error-pulse counts: ovf=%0d (exp 4) udf=%0d (exp 1)", ovf_cnt, udf_cnt);
            err_cnt = err_cnt + 1;
        end

        $display("==============================================================");
        $display("SANITY SUMMARY: WR_OK=%0d RD_OK=%0d OVF=%0d UDF=%0d ERRORS=%0d",
                 wr_ok_cnt, rd_ok_cnt, ovf_cnt, udf_cnt, err_cnt);
        if (err_cnt == 0) begin
            $display("SANITY RESULT: PASS");
        end else begin
            $display("SANITY RESULT: FAIL");
        end
        $display("==============================================================");
        $finish;
    end

endmodule

`default_nettype wire
