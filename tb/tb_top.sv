//------------------------------------------------------------------------------
// File        : tb/tb_top.sv
// Description : Top-level SystemVerilog testbench harness for async_fifo.
//               Generates independent fw_clk/fr_clk (configured via plusargs),
//               drives startup and optional mid-op resets, instantiates DUT,
//               binds SVA assertions, configures UVM VIFs, and starts run_test().
//------------------------------------------------------------------------------
`ifndef FIFO_DATA_WIDTH
  `define FIFO_DATA_WIDTH 8
`endif

`ifndef FIFO_ADDR_WIDTH
  `define FIFO_ADDR_WIDTH 7
`endif

module tb_top;

    import uvm_pkg::*;
    `include "uvm_macros.svh"
    import fifo_tb_pkg::*;
    import fifo_test_pkg::*;

    localparam int DATA_WIDTH = `FIFO_DATA_WIDTH;
    localparam int ADDR_WIDTH = `FIFO_ADDR_WIDTH;

    logic fw_clk = 1'b0;
    logic fr_clk = 1'b0;
    logic w_res  = 1'b0;
    logic r_res  = 1'b0;

    // Clock & reset configuration parsed once at t=0 before starting clocks.
    realtime     w_period_ns      = 10.0;
    realtime     r_period_ns      = 10.0;
    realtime     r_phase_ns       = 0.0;
    int unsigned mid_rst_delay_ns = 0;
    int unsigned mid_rst_cycles   = 5;
    bit          cfg_ready        = 1'b0;

    // Interfaces per clock domain
    fifo_wr_if #(.DATA_WIDTH(DATA_WIDTH)) wr_if (.fw_clk(fw_clk), .w_res(w_res));
    fifo_rd_if #(.DATA_WIDTH(DATA_WIDTH)) rd_if (.fr_clk(fr_clk), .r_res(r_res));

    // Read-only DUT instantiation (rtl/Async_fifo_rtl.sv)
    async_fifo #(
        .DATA_WIDTH (DATA_WIDTH),
        .ADDR_WIDTH (ADDR_WIDTH)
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

    // Bind SVA assertions + paired cover properties directly to DUT internals
    bind async_fifo fifo_sva #(
        .DATA_WIDTH (DATA_WIDTH),
        .ADDR_WIDTH (ADDR_WIDTH)
    ) u_fifo_sva (
        .fw_clk     (fw_clk),
        .fr_clk     (fr_clk),
        .w_res      (w_res),
        .r_res      (r_res),
        .w_en       (w_en),
        .r_en       (r_en),
        .din        (din),
        .full       (full),
        .overflow   (overflow),
        .empty      (empty),
        .underflow  (underflow),
        .dout       (dout),
        .b_wptr     (b_wptr),
        .g_wptr     (g_wptr),
        .b_rptr     (b_rptr),
        .g_rptr     (g_rptr),
        .w_mem_slot (mem[b_wptr[ADDR_WIDTH-1:0]]),
        .r_mem_slot (mem[b_rptr[ADDR_WIDTH-1:0]])
    );

    // Parse plusargs and launch UVM test
    initial begin
        void'($value$plusargs("W_PERIOD_NS=%f", w_period_ns));
        void'($value$plusargs("R_PERIOD_NS=%f", r_period_ns));
        void'($value$plusargs("R_PHASE_NS=%f", r_phase_ns));
        void'($value$plusargs("MID_RESET_NS=%d", mid_rst_delay_ns));
        void'($value$plusargs("MID_RESET_CYCLES=%d", mid_rst_cycles));

        if (w_period_ns <= 0.0) w_period_ns = 10.0;
        if (r_period_ns <= 0.0) r_period_ns = 10.0;
        if (r_phase_ns  <  0.0) r_phase_ns  = 0.0;
        if (mid_rst_cycles < 1) mid_rst_cycles = 5;

        cfg_ready = 1'b1;

        // Share virtual interfaces & clock configuration with UVM components.
        uvm_config_db #(virtual fifo_wr_if #(DATA_WIDTH))::set(null, "*", "wr_vif", wr_if);
        uvm_config_db #(virtual fifo_rd_if #(DATA_WIDTH))::set(null, "*", "rd_vif", rd_if);
        uvm_config_db #(realtime)::set(null, "*", "w_period_ns", w_period_ns);
        uvm_config_db #(realtime)::set(null, "*", "r_period_ns", r_period_ns);

        if ($test$plusargs("DUMP_VCD")) begin
            $dumpfile("sim/waves/async_fifo.vcd");
            $dumpvars(0, tb_top);
        end
`ifdef VCS_FSDB
        if ($test$plusargs("DUMP_FSDB")) begin
            $fsdbDumpvars(0, tb_top);
        end
`endif

        run_test();
    end

    // Independent write clock generator
    initial begin
        wait (cfg_ready);
        forever #(w_period_ns / 2.0) fw_clk = ~fw_clk;
    end

    // Independent read clock generator (with optional phase skew)
    initial begin
        wait (cfg_ready);
        if (r_phase_ns > 0.0) #(r_phase_ns);
        forever #(r_period_ns / 2.0) fr_clk = ~fr_clk;
    end

    // Simultaneous startup reset (>= 5 slower clock cycles) + optional F-10 reset
    initial begin
        w_res = 1'b0;
        r_res = 1'b0;
        wait (cfg_ready);

        fork
            repeat (5) @(posedge fw_clk);
            repeat (5) @(posedge fr_clk);
        join
        #0.1;
        w_res = 1'b1;
        r_res = 1'b1;

        if (mid_rst_delay_ns > 0) begin
            #(mid_rst_delay_ns);
            w_res = 1'b0;
            r_res = 1'b0;
            fork
                repeat (mid_rst_cycles) @(posedge fw_clk);
                repeat (mid_rst_cycles) @(posedge fr_clk);
            join
            #0.1;
            w_res = 1'b1;
            r_res = 1'b1;
        end
    end

endmodule : tb_top
