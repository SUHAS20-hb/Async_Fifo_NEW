// =============================================================================
// File    : fifo_scoreboard.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Dual-channel reference model scoreboard checking data order,
//           registered dout hold, overflow/underflow pulses, and drain state.
// =============================================================================

class fifo_scoreboard extends uvm_scoreboard;

    `uvm_component_utils(fifo_scoreboard)

    //--------------------------------------------------------------------------
    // Analysis FIFOs (one per monitor)
    //--------------------------------------------------------------------------
    uvm_tlm_analysis_fifo #(fifo_wr_xtn) fifo_wr_h;
    uvm_tlm_analysis_fifo #(fifo_rd_xtn) fifo_rd_h;

    //--------------------------------------------------------------------------
    // Golden reference model state
    //--------------------------------------------------------------------------
    bit [`FIFO_DATA_W-1:0]   exp_q[$];
    logic [`FIFO_DATA_W-1:0] last_dout = '0;

    //--------------------------------------------------------------------------
    // Statistics counters
    //--------------------------------------------------------------------------
    int unsigned wr_ok_cnt   = 0;
    int unsigned wr_ovf_cnt  = 0;
    int unsigned ovf_pin_cnt = 0;
    int unsigned rd_ok_cnt   = 0;
    int unsigned rd_udf_cnt  = 0;
    int unsigned udf_pin_cnt = 0;
    int unsigned pass_cnt    = 0;
    int unsigned fail_cnt    = 0;
    int unsigned rst_cnt     = 0;

    //--------------------------------------------------------------------------
    // Extern method prototypes
    //--------------------------------------------------------------------------
    extern function new(string name = "fifo_scoreboard", uvm_component parent = null);
    extern function void build_phase(uvm_phase phase);
    extern task run_phase(uvm_phase phase);
    extern function void check_wr_xtn(fifo_wr_xtn wxtn);
    extern function void check_rd_xtn(fifo_rd_xtn rxtn);
    extern function void check_phase(uvm_phase phase);
    extern function void report_phase(uvm_phase phase);

endclass : fifo_scoreboard

//----------------- new method -------------------//
function fifo_scoreboard::new(string name = "fifo_scoreboard", uvm_component parent = null);
    super.new(name, parent);
endfunction : new

//----------------- build_phase method -------------------//
function void fifo_scoreboard::build_phase(uvm_phase phase);
    super.build_phase(phase);
    fifo_wr_h = new("fifo_wr_h", this);
    fifo_rd_h = new("fifo_rd_h", this);
endfunction : build_phase

//----------------- run_phase method -------------------//
task fifo_scoreboard::run_phase(uvm_phase phase);
    fifo_wr_xtn wxtn;
    fifo_rd_xtn rxtn;

    fork
        forever begin
            fifo_wr_h.get(wxtn);
            check_wr_xtn(wxtn);
        end
        forever begin
            fifo_rd_h.get(rxtn);
            check_rd_xtn(rxtn);
        end
    join
endtask : run_phase

//----------------- check_wr_xtn method -------------------//
function void fifo_scoreboard::check_wr_xtn(fifo_wr_xtn wxtn);
    if (!wxtn.w_res) begin
        exp_q.delete();
        last_dout = '0;
        rst_cnt++;
        `uvm_info("SB_RST",
                  $sformatf("Write reset observed at t=%0t; flushed golden queue", $time),
                  UVM_LOW)
        return;
    end

    if (wxtn.w_en && !wxtn.full) begin
        exp_q.push_back(wxtn.din);
        wr_ok_cnt++;
        `uvm_info("SB_WR",
                  $sformatf("Accepted write din=0x%0h (model_q_size=%0d)", wxtn.din, exp_q.size()),
                  UVM_HIGH)
        if (wxtn.overflow !== 1'b0) begin
            fail_cnt++;
            `uvm_error("SB_WR_ERR",
                       $sformatf("Unexpected overflow=1 on valid write!\n%s", wxtn.sprint()))
        end
    end else if (wxtn.w_en && wxtn.full) begin
        wr_ovf_cnt++;
        if (wxtn.overflow === 1'b1) begin
            ovf_pin_cnt++;
        end else begin
            fail_cnt++;
            `uvm_error("SB_OVF_ERR",
                       $sformatf("Missing overflow=1 pulse when writing while full!\n%s", wxtn.sprint()))
        end
    end else begin
        if (wxtn.overflow !== 1'b0) begin
            fail_cnt++;
            `uvm_error("SB_WR_ERR",
                       $sformatf("Unexpected overflow=1 when w_en=0!\n%s", wxtn.sprint()))
        end
    end
endfunction : check_wr_xtn

//----------------- check_rd_xtn method -------------------//
function void fifo_scoreboard::check_rd_xtn(fifo_rd_xtn rxtn);
    bit [`FIFO_DATA_W-1:0] exp_data;

    if (!rxtn.r_res) begin
        last_dout = '0;
        return;
    end

    if (rxtn.r_en && !rxtn.empty) begin
        if (exp_q.size() == 0) begin
            fail_cnt++;
            `uvm_error("SB_RD_EMPTY",
                       $sformatf("DUT read observed when golden queue is empty!\n%s", rxtn.sprint()))
            return;
        end

        exp_data = exp_q.pop_front();
        rd_ok_cnt++;
        if (rxtn.underflow !== 1'b0) begin
            fail_cnt++;
            `uvm_error("SB_RD_ERR",
                       $sformatf("Unexpected underflow=1 on valid read!\n%s", rxtn.sprint()))
        end

        if (rxtn.dout !== exp_data) begin
            fail_cnt++;
            `uvm_error("SB_DATA_MISMATCH",
                       $sformatf("Data mismatch: expected=0x%0h observed=0x%0h\n%s",
                                 exp_data, rxtn.dout, rxtn.sprint()))
        end else begin
            pass_cnt++;
            `uvm_info("SB_RD_OK",
                      $sformatf("Matched dout=0x%0h (rem=%0d)", rxtn.dout, exp_q.size()),
                      UVM_HIGH)
        end
        last_dout = exp_data;
    end else if (rxtn.r_en && rxtn.empty) begin
        rd_udf_cnt++;
        if (rxtn.underflow === 1'b1) begin
            udf_pin_cnt++;
        end else begin
            fail_cnt++;
            `uvm_error("SB_UDF_ERR",
                       $sformatf("Missing underflow=1 pulse when reading while empty!\n%s", rxtn.sprint()))
        end
        if (rxtn.dout !== last_dout) begin
            fail_cnt++;
            `uvm_error("SB_DOUT_HOLD",
                       $sformatf("dout corrupted on underflow: expected_hold=0x%0h observed=0x%0h\n%s",
                                 last_dout, rxtn.dout, rxtn.sprint()))
        end
    end else begin
        if (rxtn.underflow !== 1'b0) begin
            fail_cnt++;
            `uvm_error("SB_RD_ERR",
                       $sformatf("Unexpected underflow=1 when r_en=0!\n%s", rxtn.sprint()))
        end
        if (rxtn.dout !== last_dout) begin
            fail_cnt++;
            `uvm_error("SB_DOUT_HOLD",
                       $sformatf("dout changed while idle: expected_hold=0x%0h observed=0x%0h\n%s",
                                 last_dout, rxtn.dout, rxtn.sprint()))
        end
    end
endfunction : check_rd_xtn

//----------------- check_phase method -------------------//
function void fifo_scoreboard::check_phase(uvm_phase phase);
    super.check_phase(phase);
    if (exp_q.size() != 0) begin
        `uvm_error("SB_CHECK",
                   $sformatf("Golden queue non-empty at end of test (%0d un-drained words)", exp_q.size()))
    end
    if (fail_cnt != 0) begin
        `uvm_error("SB_CHECK",
                   $sformatf("Scoreboard finished with %0d comparison/protocol failures", fail_cnt))
    end
endfunction : check_phase

//----------------- report_phase method -------------------//
function void fifo_scoreboard::report_phase(uvm_phase phase);
    `uvm_info("SB_SUMMARY",
              $sformatf("WR_OK=%0d WR_OVF=%0d (OVF_PIN=%0d) RD_OK=%0d RD_UDF=%0d (UDF_PIN=%0d) PASS=%0d FAIL=%0d REM=%0d RSTS=%0d",
                        wr_ok_cnt, wr_ovf_cnt, ovf_pin_cnt,
                        rd_ok_cnt, rd_udf_cnt, udf_pin_cnt,
                        pass_cnt, fail_cnt, exp_q.size(), rst_cnt),
              UVM_LOW)
endfunction : report_phase
