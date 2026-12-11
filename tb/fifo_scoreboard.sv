//------------------------------------------------------------------------------
// File        : tb/fifo_scoreboard.sv
// Description : Independent UVM scoreboard & golden-queue reference model for
//               async_fifo. Checks FIFO read data order via golden_q[$] AND
//               verifies 1-cycle registered overflow / underflow error pulses.
//------------------------------------------------------------------------------
`ifndef FIFO_SCOREBOARD_SV
`define FIFO_SCOREBOARD_SV

`ifndef FIFO_DATA_WIDTH
  `define FIFO_DATA_WIDTH 8
`endif

`ifndef FIFO_ADDR_WIDTH
  `define FIFO_ADDR_WIDTH 7
`endif

`uvm_analysis_imp_decl(_wr)
`uvm_analysis_imp_decl(_rd)

class fifo_scoreboard extends uvm_scoreboard;

    `uvm_component_utils(fifo_scoreboard)

    localparam int DEPTH = (1 << `FIFO_ADDR_WIDTH);

    uvm_analysis_imp_wr #(fifo_wr_seq_item, fifo_scoreboard) wr_imp;
    uvm_analysis_imp_rd #(fifo_rd_seq_item, fifo_scoreboard) rd_imp;

    // Independent behavioral golden queue predicting exact FIFO output order.
    protected logic [`FIFO_DATA_WIDTH-1:0] golden_q[$];

    // 1-cycle delayed error-pulse expectations matching RTL overflow/underflow.
    protected bit exp_overflow;
    protected bit exp_underflow;

    // Test knobs (configured via uvm_config_db if needed, e.g., reset-only test).
    bit expect_empty_at_end  = 1'b1;
    bit allow_zero_transfers = 1'b0;

    // Verified statistics reported at end of test.
    int unsigned wr_accepted_cnt;
    int unsigned wr_ignored_full_cnt;
    int unsigned rd_accepted_cnt;
    int unsigned rd_ignored_empty_cnt;
    int unsigned ovf_pulse_pass_cnt;
    int unsigned udf_pulse_pass_cnt;
    int unsigned cmp_pass_cnt;
    int unsigned cmp_fail_cnt;
    int unsigned reset_events_cnt;

    protected bit in_reset_state;

    function new(string name = "fifo_scoreboard", uvm_component parent = null);
        super.new(name, parent);
        wr_imp = new("wr_imp", this);
        rd_imp = new("rd_imp", this);
    endfunction : new

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        void'(uvm_config_db #(bit)::get(this, "", "expect_empty_at_end", expect_empty_at_end));
        void'(uvm_config_db #(bit)::get(this, "", "allow_zero_transfers", allow_zero_transfers));
    endfunction : build_phase

    function int unsigned get_occupancy();
        return golden_q.size();
    endfunction : get_occupancy

    // Called immediately on fw_clk monitor broadcast.
    function void write_wr(fifo_wr_seq_item tr);
        if (tr.is_reset) begin
            exp_overflow = 1'b0;
            if (!in_reset_state || (golden_q.size() > 0)) begin
                golden_q.delete();
                reset_events_cnt++;
                in_reset_state = 1'b1;
                `uvm_info("SB_RST", $sformatf("Write reset observed at t=%0t; flushed golden queue", tr.sample_time), UVM_MEDIUM)
            end
            return;
        end

        in_reset_state = 1'b0;

        // Check registered overflow flag against previous fw_clk cycle's (w_en && full)
        if ($isunknown(tr.overflow) || (tr.overflow !== exp_overflow)) begin
            cmp_fail_cnt++;
            `uvm_error("SB_OVF_MISMATCH", $sformatf(
                "Overflow flag mismatch: expected=%0b observed=%0b (t=%0t)",
                exp_overflow, tr.overflow, tr.sample_time
            ))
        end else if (exp_overflow) begin
            ovf_pulse_pass_cnt++;
        end

        // Predict next cycle's overflow pulse from current (w_en && full)
        exp_overflow = (tr.w_en && (tr.full === 1'b1));

        if (tr.accepted) begin
            if (golden_q.size() >= DEPTH) begin
                cmp_fail_cnt++;
                `uvm_error("SB_OVERFLOW", $sformatf(
                    "Accepted write when golden queue already at DEPTH=%0d (din=0x%0h t=%0t)",
                    DEPTH, tr.din, tr.sample_time
                ))
            end else begin
                golden_q.push_back(tr.din);
                wr_accepted_cnt++;
            end
        end else if (tr.w_en && (tr.full === 1'b1)) begin
            wr_ignored_full_cnt++;
        end
    endfunction : write_wr

    // Called immediately on fr_clk monitor broadcast.
    function void write_rd(fifo_rd_seq_item tr);
        logic [`FIFO_DATA_WIDTH-1:0] exp_data;

        if (tr.is_reset) begin
            exp_underflow = 1'b0;
            golden_q.delete();
            return;
        end

        // Check registered underflow flag against previous fr_clk cycle's (r_en && empty)
        if ($isunknown(tr.underflow) || (tr.underflow !== exp_underflow)) begin
            cmp_fail_cnt++;
            `uvm_error("SB_UDF_MISMATCH", $sformatf(
                "Underflow flag mismatch: expected=%0b observed=%0b (t=%0t)",
                exp_underflow, tr.underflow, tr.sample_time
            ))
        end else if (exp_underflow) begin
            udf_pulse_pass_cnt++;
        end

        // Predict next cycle's underflow pulse from current (r_en && empty)
        exp_underflow = tr.attempted_empty;

        if (tr.attempted_empty) begin
            rd_ignored_empty_cnt++;
        end

        if (tr.accepted) begin
            if (golden_q.size() == 0) begin
                cmp_fail_cnt++;
                `uvm_error("SB_UNDERFLOW", $sformatf(
                    "Observed accepted read (dout=0x%0h) while golden queue is empty at t=%0t",
                    tr.dout, tr.sample_time
                ))
                return;
            end

            exp_data = golden_q.pop_front();
            rd_accepted_cnt++;

            if ($isunknown(tr.dout) || (tr.dout !== exp_data)) begin
                cmp_fail_cnt++;
                `uvm_error("SB_MISMATCH", $sformatf(
                    "FIFO data mismatch #%0d: expected=0x%0h observed=0x%0h (t=%0t)",
                    rd_accepted_cnt, exp_data, tr.dout, tr.sample_time
                ))
            end else begin
                cmp_pass_cnt++;
            end
        end
    endfunction : write_rd

    function void check_phase(uvm_phase phase);
        super.check_phase(phase);

        if (expect_empty_at_end && (golden_q.size() != 0)) begin
            `uvm_error("SB_NOT_DRAINED", $sformatf(
                "Test ended with %0d unread item(s) still in golden queue", golden_q.size()
            ))
        end

        if (!allow_zero_transfers && (cmp_pass_cnt == 0)) begin
            `uvm_error("SB_NO_TRAFFIC", "Scoreboard recorded 0 verified reads; test did not transfer data")
        end

        if (cmp_fail_cnt != 0) begin
            `uvm_error("SB_FAIL", $sformatf(
                "Scoreboard detected %0d mismatch/protocol error(s)", cmp_fail_cnt
            ))
        end
    endfunction : check_phase

    function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("SB_SUMMARY", $sformatf(
            "WR_OK=%0d WR_OVF=%0d (OVF_PIN=%0d) RD_OK=%0d RD_UDF=%0d (UDF_PIN=%0d) PASS=%0d FAIL=%0d REM=%0d RSTS=%0d",
            wr_accepted_cnt, wr_ignored_full_cnt, ovf_pulse_pass_cnt,
            rd_accepted_cnt, rd_ignored_empty_cnt, udf_pulse_pass_cnt,
            cmp_pass_cnt, cmp_fail_cnt, golden_q.size(), reset_events_cnt
        ), UVM_LOW)
    endfunction : report_phase

endclass : fifo_scoreboard

`endif // FIFO_SCOREBOARD_SV
