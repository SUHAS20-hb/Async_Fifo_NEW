//------------------------------------------------------------------------------
// File        : tb/fifo_coverage.sv
// Description : Functional coverage collector implementing C-01 through C-12
//               from docs/vplan.md. Uses distinct analysis imp suffixes (_cov_wr,
//               _cov_rd) so it never collides with fifo_scoreboard's _wr/_rd.
//------------------------------------------------------------------------------
`ifndef FIFO_COVERAGE_SV
`define FIFO_COVERAGE_SV

`ifndef FIFO_DATA_WIDTH
  `define FIFO_DATA_WIDTH 8
`endif

`ifndef FIFO_ADDR_WIDTH
  `define FIFO_ADDR_WIDTH 7
`endif

`uvm_analysis_imp_decl(_cov_wr)
`uvm_analysis_imp_decl(_cov_rd)

class fifo_coverage extends uvm_component;

    `uvm_component_utils(fifo_coverage)

    localparam int DEPTH     = (1 << `FIFO_ADDR_WIDTH);
    localparam int PTR_WIDTH = `FIFO_ADDR_WIDTH + 1;
    localparam int OCC_NEAR_LO_MAX = (DEPTH >= 16) ? 4 : 1;
    localparam int OCC_NEAR_HI_MIN = (DEPTH >= 16) ? (DEPTH - 4) : (DEPTH - 1);
    localparam int OCC_Q1          = (DEPTH / 4);
    localparam int OCC_Q3          = ((3 * DEPTH) / 4);

    typedef enum int {
        PAT_ZERO   = 0,
        PAT_ONES   = 1,
        PAT_ALT_AA = 2,
        PAT_ALT_55 = 3,
        PAT_WALK_1 = 4,
        PAT_WALK_0 = 5,
        PAT_OTHER  = 6
    } data_pat_e;

    typedef enum int {
        CLK_FAST_W_SLOW_R  = 0,
        CLK_NEAR_EQUAL     = 1,
        CLK_SLOW_W_FAST_R  = 2
    } clk_regime_e;

    typedef enum int {
        CFG_8X128 = 0,
        CFG_16X16 = 1,
        CFG_32X8  = 2,
        CFG_OTHER = 3
    } param_cfg_e;

    uvm_analysis_imp_cov_wr #(fifo_wr_seq_item, fifo_coverage) wr_imp;
    uvm_analysis_imp_cov_rd #(fifo_rd_seq_item, fifo_coverage) rd_imp;

    // Optional reference set by fifo_env so coverage can read true golden occ.
    fifo_scoreboard sb;

    // Clock periods passed from tb_top via uvm_config_db (default 10ns / 10ns).
    realtime w_period_ns = 10.0;
    realtime r_period_ns = 10.0;

    // Shadow sample fields used by covergroups
    protected bit                         w_rst_s;
    protected bit                         w_en_s;
    protected bit                         w_full_s;
    protected bit                         w_ovf_s;
    protected bit                         r_rst_s;
    protected bit                         r_en_s;
    protected bit                         r_empty_s;
    protected bit                         r_udf_s;
    protected int unsigned                occ_s;
    protected int unsigned                sim_occ_s;
    protected data_pat_e                  wr_pat_s;
    protected data_pat_e                  rd_pat_s;
    protected clk_regime_e                clk_regime_s;
    protected param_cfg_e                 param_cfg_s;

    // Shadow pointer trackers for C-07 (wrap) and C-10 (Gray Hamming distance)
    protected bit [PTR_WIDTH-1:0]         b_wptr_shadow;
    protected bit [PTR_WIDTH-1:0]         b_rptr_shadow;
    protected bit [PTR_WIDTH-1:0]         g_wptr_prev;
    protected bit [PTR_WIDTH-1:0]         g_rptr_prev;
    protected int unsigned                w_gray_hd_s;
    protected int unsigned                r_gray_hd_s;

    // Overlap tracking for simultaneous R/W coverage (C-04) & pre-reset occ (C-12)
    protected bit                         last_wr_active;
    protected bit                         last_rd_active;
    protected bit                         clk_sampled_once;
    protected bit                         mid_reset_seen;
    protected int unsigned                last_occ_before_rst;

    // -------------------------------------------------------------------------
    // Covergroups (Minimum scope: C-01 .. C-10)
    // -------------------------------------------------------------------------
    covergroup cg_wr_domain;
        option.per_instance = 1;
        // C-01 (write reset x full)
        cp_w_rst: coverpoint w_rst_s {
            bins in_reset = {1'b1};
            bins released = {1'b0};
        }
        cp_full: coverpoint w_full_s {
            bins not_full = {1'b0};
            bins is_full  = {1'b1};
            // C-06 (full transitions)
            bins rise     = (1'b0 => 1'b1);
            bins fall     = (1'b1 => 1'b0);
        }
        cx_w_rst_full: cross cp_w_rst, cp_full {
            ignore_bins rst_cannot_be_full = binsof(cp_w_rst) intersect {1'b1} &&
                                             binsof(cp_full)  intersect {1'b1};
        }

        // C-02 (write handshake out of reset)
        cp_w_en: coverpoint w_en_s iff (!w_rst_s) {
            bins low  = {1'b0};
            bins high = {1'b1};
        }
        cp_full_active: coverpoint w_full_s iff (!w_rst_s) {
            bins not_full = {1'b0};
            bins is_full  = {1'b1};
        }
        cx_wr_hs: cross cp_w_en, cp_full_active;

        // C-07 (write pointer wrap-around)
        cp_bwptr_wrap: coverpoint b_wptr_shadow iff (!w_rst_s) {
            bins half_wrap = ((DEPTH - 1) => DEPTH);
            bins full_wrap = ((2 * DEPTH - 1) => 0);
        }

        // C-10 (Gray pointer step Hamming distance)
        cp_gwptr_hd: coverpoint w_gray_hd_s iff (!w_rst_s) {
            bins hold   = {0};
            bins step_1 = {1};
            illegal_bins multi_bit_jump = {[2 : PTR_WIDTH]};
        }

        // C-13 (Hardware overflow error pulse)
        cp_overflow: coverpoint w_ovf_s iff (!w_rst_s) {
            bins low   = {1'b0};
            bins high  = {1'b1};
            bins pulse = (1'b0 => 1'b1 => 1'b0);
        }
    endgroup : cg_wr_domain

    covergroup cg_rd_domain;
        option.per_instance = 1;
        // C-01 (read reset x empty)
        cp_r_rst: coverpoint r_rst_s {
            bins in_reset = {1'b1};
            bins released = {1'b0};
        }
        cp_empty: coverpoint r_empty_s {
            bins not_empty = {1'b0};
            bins is_empty  = {1'b1};
            // C-06 (empty transitions)
            bins fall      = (1'b1 => 1'b0);
            bins rise      = (1'b0 => 1'b1);
        }
        cx_r_rst_empty: cross cp_r_rst, cp_empty {
            ignore_bins rst_must_be_empty = binsof(cp_r_rst)  intersect {1'b1} &&
                                            binsof(cp_empty)  intersect {1'b0};
        }

        // C-03 (read handshake out of reset)
        cp_r_en: coverpoint r_en_s iff (!r_rst_s) {
            bins low  = {1'b0};
            bins high = {1'b1};
        }
        cp_empty_active: coverpoint r_empty_s iff (!r_rst_s) {
            bins not_empty = {1'b0};
            bins is_empty  = {1'b1};
        }
        cx_rd_hs: cross cp_r_en, cp_empty_active;

        // C-07 (read pointer wrap-around)
        cp_brptr_wrap: coverpoint b_rptr_shadow iff (!r_rst_s) {
            bins half_wrap = ((DEPTH - 1) => DEPTH);
            bins full_wrap = ((2 * DEPTH - 1) => 0);
        }

        // C-10 (Gray pointer step Hamming distance)
        cp_grptr_hd: coverpoint r_gray_hd_s iff (!r_rst_s) {
            bins hold   = {0};
            bins step_1 = {1};
            illegal_bins multi_bit_jump = {[2 : PTR_WIDTH]};
        }

        // C-14 (Hardware underflow error pulse)
        cp_underflow: coverpoint r_udf_s iff (!r_rst_s) {
            bins low   = {1'b0};
            bins high  = {1'b1};
            bins pulse = (1'b0 => 1'b1 => 1'b0);
        }
    endgroup : cg_rd_domain

    // C-04: Simultaneous R/W occupancy overlap
    covergroup cg_sim_rw;
        option.per_instance = 1;
        cp_sim_occ: coverpoint sim_occ_s {
            bins sim_rw_near_empty = {[1 : OCC_NEAR_LO_MAX]};
            bins sim_rw_mid        = {[(OCC_NEAR_LO_MAX + 1) : (OCC_NEAR_HI_MIN - 1)]};
            bins sim_rw_near_full  = {[OCC_NEAR_HI_MIN : (DEPTH - 1)]};
        }
    endgroup : cg_sim_rw

    // C-05: True occupancy buckets
    covergroup cg_occ;
        option.per_instance = 1;
        cp_occ: coverpoint occ_s {
            bins occ_empty = {0};
            bins occ_low   = {[1 : (OCC_Q1 - 1)]};
            bins occ_mid   = {[OCC_Q1 : (OCC_Q3 - 1)]};
            bins occ_high  = {[OCC_Q3 : (DEPTH - 1)]};
            bins occ_full  = {DEPTH};
        }
    endgroup : cg_occ

    // C-08: Clock ratio regimes
    covergroup cg_clk_ratio;
        option.per_instance = 1;
        cp_regime: coverpoint clk_regime_s {
            bins fast_w_slow_r      = {CLK_FAST_W_SLOW_R};
            bins near_equal_shifted = {CLK_NEAR_EQUAL};
            bins slow_w_fast_r      = {CLK_SLOW_W_FAST_R};
        }
    endgroup : cg_clk_ratio

    // C-09: Payload data corner patterns (write & read)
    covergroup cg_wr_data;
        option.per_instance = 1;
        cp_pat: coverpoint wr_pat_s {
            bins all_zeros = {PAT_ZERO};
            bins all_ones  = {PAT_ONES};
            bins alt_aa    = {PAT_ALT_AA};
            bins alt_55    = {PAT_ALT_55};
            bins walking_1 = {PAT_WALK_1};
            bins walking_0 = {PAT_WALK_0};
            bins random    = {PAT_OTHER};
        }
    endgroup : cg_wr_data

    covergroup cg_rd_data;
        option.per_instance = 1;
        cp_pat: coverpoint rd_pat_s {
            bins all_zeros = {PAT_ZERO};
            bins all_ones  = {PAT_ONES};
            bins alt_aa    = {PAT_ALT_AA};
            bins alt_55    = {PAT_ALT_55};
            bins walking_1 = {PAT_WALK_1};
            bins walking_0 = {PAT_WALK_0};
            bins random    = {PAT_OTHER};
        }
    endgroup : cg_rd_data

    // -------------------------------------------------------------------------
    // Stretch Covergroups (C-11 & C-12) — kept separate from minimum scope
    // -------------------------------------------------------------------------
    covergroup cg_stretch_param;
        option.per_instance = 1;
        cp_cfg: coverpoint param_cfg_s {
            bins cfg_8x128 = {CFG_8X128};
            bins cfg_16x16 = {CFG_16X16};
            bins cfg_32x8  = {CFG_32X8};
        }
    endgroup : cg_stretch_param

    covergroup cg_stretch_mid_reset;
        option.per_instance = 1;
        cp_mid_rst_occ: coverpoint occ_s {
            bins rst_at_empty = {0};
            bins rst_at_mid   = {[1 : (DEPTH - 1)]};
            bins rst_at_full  = {DEPTH};
        }
    endgroup : cg_stretch_mid_reset

    function new(string name = "fifo_coverage", uvm_component parent = null);
        super.new(name, parent);
        wr_imp = new("wr_imp", this);
        rd_imp = new("rd_imp", this);

        cg_wr_domain         = new();
        cg_rd_domain         = new();
        cg_sim_rw            = new();
        cg_occ               = new();
        cg_clk_ratio         = new();
        cg_wr_data           = new();
        cg_rd_data           = new();
        cg_stretch_param     = new();
        cg_stretch_mid_reset = new();
    endfunction : new

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        void'(uvm_config_db #(realtime)::get(this, "", "w_period_ns", w_period_ns));
        void'(uvm_config_db #(realtime)::get(this, "", "r_period_ns", r_period_ns));

        if (r_period_ns >= (2.5 * w_period_ns)) begin
            clk_regime_s = CLK_FAST_W_SLOW_R;
        end else if (w_period_ns >= (2.5 * r_period_ns)) begin
            clk_regime_s = CLK_SLOW_W_FAST_R;
        end else begin
            clk_regime_s = CLK_NEAR_EQUAL;
        end

        if (`FIFO_DATA_WIDTH == 8 && `FIFO_ADDR_WIDTH == 7)       param_cfg_s = CFG_8X128;
        else if (`FIFO_DATA_WIDTH == 16 && `FIFO_ADDR_WIDTH == 4) param_cfg_s = CFG_16X16;
        else if (`FIFO_DATA_WIDTH == 32 && `FIFO_ADDR_WIDTH == 3) param_cfg_s = CFG_32X8;
        else                                                      param_cfg_s = CFG_OTHER;
    endfunction : build_phase

    protected function data_pat_e classify_data(logic [`FIFO_DATA_WIDTH-1:0] val);
        bit [`FIFO_DATA_WIDTH-1:0] v;
        bit [`FIFO_DATA_WIDTH-1:0] aa_pat;
        bit [`FIFO_DATA_WIDTH-1:0] p55_pat;

        if ($isunknown(val)) return PAT_OTHER;
        v = val;

        if (v == '0) return PAT_ZERO;
        if (v == {`FIFO_DATA_WIDTH{1'b1}}) return PAT_ONES;

        for (int i = 0; (i + 8) <= `FIFO_DATA_WIDTH; i += 8) begin
            aa_pat[i +: 8]  = 8'hAA;
            p55_pat[i +: 8] = 8'h55;
        end
        if (v == aa_pat)  return PAT_ALT_AA;
        if (v == p55_pat) return PAT_ALT_55;

        if ($onehot(v))  return PAT_WALK_1;
        if ($onehot(~v)) return PAT_WALK_0;
        return PAT_OTHER;
    endfunction : classify_data

    protected function bit [PTR_WIDTH-1:0] bin2gray(bit [PTR_WIDTH-1:0] b);
        return (b >> 1) ^ b;
    endfunction : bin2gray

    protected function int unsigned current_occ();
        if (sb != null) return sb.get_occupancy();
        return 0;
    endfunction : current_occ

    function void write_cov_wr(fifo_wr_seq_item tr);
        bit [PTR_WIDTH-1:0] g_cur;

        w_rst_s = tr.is_reset;
        w_en_s  = tr.w_en;
        if (!$isunknown(tr.full)) begin
            w_full_s = tr.full;
        end
        if (!$isunknown(tr.overflow)) begin
            w_ovf_s = tr.overflow;
        end

        if (tr.is_reset) begin
            if (!mid_reset_seen && (sb != null) && (sb.wr_accepted_cnt > 0)) begin
                occ_s = last_occ_before_rst;
                cg_stretch_mid_reset.sample();
                mid_reset_seen = 1'b1;
            end
            b_wptr_shadow       = '0;
            g_wptr_prev         = '0;
            w_gray_hd_s         = 0;
            w_ovf_s             = 1'b0;
            last_wr_active      = 1'b0;
            last_occ_before_rst = 0;
            cg_wr_domain.sample();
            return;
        end

        mid_reset_seen = 1'b0;

        if (!clk_sampled_once) begin
            cg_clk_ratio.sample();
            cg_stretch_param.sample();
            clk_sampled_once = 1'b1;
        end

        if (tr.accepted) begin
            b_wptr_shadow = b_wptr_shadow + 1'b1;
            g_cur         = bin2gray(b_wptr_shadow);
            w_gray_hd_s   = $countones(g_cur ^ g_wptr_prev);
            g_wptr_prev   = g_cur;

            wr_pat_s = classify_data(tr.din);
            cg_wr_data.sample();
            last_wr_active = 1'b1;
        end else begin
            w_gray_hd_s    = 0;
            last_wr_active = 1'b0;
        end

        occ_s               = current_occ();
        last_occ_before_rst = occ_s;
        cg_occ.sample();
        cg_wr_domain.sample();

        if (last_wr_active && last_rd_active && (occ_s > 0) && (occ_s < DEPTH)) begin
            sim_occ_s = occ_s;
            cg_sim_rw.sample();
        end
    endfunction : write_cov_wr

    function void write_cov_rd(fifo_rd_seq_item tr);
        bit [PTR_WIDTH-1:0] g_cur;

        r_rst_s = tr.is_reset;
        r_en_s  = tr.r_en;
        if (!$isunknown(tr.empty)) begin
            r_empty_s = tr.empty;
        end
        if (!$isunknown(tr.underflow)) begin
            r_udf_s = tr.underflow;
        end

        if (tr.is_reset) begin
            b_rptr_shadow  = '0;
            g_rptr_prev    = '0;
            r_gray_hd_s    = 0;
            r_udf_s        = 1'b0;
            last_rd_active = 1'b0;
            cg_rd_domain.sample();
            return;
        end

        if (tr.r_en && (tr.empty === 1'b0)) begin
            b_rptr_shadow  = b_rptr_shadow + 1'b1;
            g_cur          = bin2gray(b_rptr_shadow);
            r_gray_hd_s    = $countones(g_cur ^ g_rptr_prev);
            g_rptr_prev    = g_cur;
            last_rd_active = 1'b1;
        end else begin
            r_gray_hd_s    = 0;
            last_rd_active = 1'b0;
        end

        if (tr.accepted) begin
            rd_pat_s = classify_data(tr.dout);
            cg_rd_data.sample();
        end

        occ_s               = current_occ();
        last_occ_before_rst = occ_s;
        cg_occ.sample();
        cg_rd_domain.sample();

        if (last_wr_active && last_rd_active && (occ_s > 0) && (occ_s < DEPTH)) begin
            sim_occ_s = occ_s;
            cg_sim_rw.sample();
        end
    endfunction : write_cov_rd

    function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("COV_SUMMARY", $sformatf(
            "MinCov: wr=%.1f%% rd=%.1f%% sim_rw=%.1f%% occ=%.1f%% clk=%.1f%% wr_data=%.1f%% rd_data=%.1f%% | Stretch: param=%.1f%% mid_rst=%.1f%%",
            cg_wr_domain.get_inst_coverage(),
            cg_rd_domain.get_inst_coverage(),
            cg_sim_rw.get_inst_coverage(),
            cg_occ.get_inst_coverage(),
            cg_clk_ratio.get_inst_coverage(),
            cg_wr_data.get_inst_coverage(),
            cg_rd_data.get_inst_coverage(),
            cg_stretch_param.get_inst_coverage(),
            cg_stretch_mid_reset.get_inst_coverage()
        ), UVM_LOW)
    endfunction : report_phase

endclass : fifo_coverage

`endif // FIFO_COVERAGE_SV
