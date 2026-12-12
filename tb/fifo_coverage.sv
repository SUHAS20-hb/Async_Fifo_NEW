// =============================================================================
// File    : fifo_coverage.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Functional coverage collector covering V-plan C-01..C-10 with
//           per-instance tracking and minimum vs. stretch isolation.
// =============================================================================

`uvm_analysis_imp_decl(_wr)
`uvm_analysis_imp_decl(_rd)

class fifo_coverage extends uvm_component;

    `uvm_component_utils(fifo_coverage)

    //--------------------------------------------------------------------------
    // Analysis ports and config handle
    //--------------------------------------------------------------------------
    uvm_analysis_imp_wr #(fifo_wr_xtn, fifo_coverage) wr_imp;
    uvm_analysis_imp_rd #(fifo_rd_xtn, fifo_coverage) rd_imp;
    fifo_env_config m_cfg;

    //--------------------------------------------------------------------------
    // Sample variables and shadow model state
    //--------------------------------------------------------------------------
    fifo_wr_xtn  cur_wxtn;
    fifo_rd_xtn  cur_rxtn;
    int unsigned occ_cnt     = 0;
    int unsigned total_wr    = 0;
    int          geom_data_w = `FIFO_DATA_W;
    bit          wr_active   = 1'b0;
    bit          rd_active   = 1'b0;
    bit          sim_rw_seen = 1'b0;
    bit          saw_rst_low = 1'b0;
    bit          saw_mid_rst = 1'b0;
    bit          wrap_done   = 1'b0;
    clk_regime_e sampled_clk = CLK_FAST_WR_SLOW_RD;

    //--------------------------------------------------------------------------
    // Covergroups (Part 4/6: option.per_instance = 1)
    //--------------------------------------------------------------------------
    // Covers V-plan C-01, C-02, C-03, C-07 (wr), C-08 (wr)
    covergroup cg_wr;
        option.per_instance = 1;

        cp_reset_state : coverpoint cur_wxtn.w_res {
            bins rst_low     = {1'b0};
            bins rst_high    = {1'b1};
            bins rst_release = (1'b0 => 1'b1);
        }

        cp_w_en : coverpoint cur_wxtn.w_en;
        cp_full : coverpoint cur_wxtn.full;

        cx_wr_en_x_full : cross cp_w_en, cp_full {
            // Monitor emits w_en=1 cycles when active and w_en=0 only during reset.
            ignore_bins idle_during_full = binsof(cp_w_en) intersect {1'b0} && binsof(cp_full) intersect {1'b1};
        }

        cp_overflow_pulse : coverpoint cur_wxtn.overflow {
            bins ovf_zero = {1'b0};
            bins ovf_one  = {1'b1};
        }

        cp_wr_data_pat : coverpoint cur_wxtn.din {
            bins all_zeros = {'0};
            bins all_ones  = {{`FIFO_DATA_W{1'b1}}};
            bins alt_aa    = {`FIFO_DATA_W'('hAA)};
            bins alt_55    = {`FIFO_DATA_W'('h55)};
            bins walk_bits = {
                `FIFO_DATA_W'('h01), `FIFO_DATA_W'('h02), `FIFO_DATA_W'('h04), `FIFO_DATA_W'('h08),
                `FIFO_DATA_W'('h10), `FIFO_DATA_W'('h20), `FIFO_DATA_W'('h40), `FIFO_DATA_W'('h80)
            };
            bins range_lo  = {[8'h03:8'h3F]};
            bins range_mid = {[8'h41:8'hBF]};
            bins range_hi  = {[8'hC0:8'hFE]};
        }

        cp_wr_delay : coverpoint cur_wxtn.xtn_delay {
            bins back_to_back = {0};
            bins short_gap    = {[1:2]};
            bins long_gap     = {[3:1000]};
        }
    endgroup : cg_wr

    // Covers V-plan C-04, C-05, C-07 (rd), C-08 (rd)
    covergroup cg_rd;
        option.per_instance = 1;

        cp_r_en  : coverpoint cur_rxtn.r_en;
        cp_empty : coverpoint cur_rxtn.empty;

        cx_rd_en_x_empty : cross cp_r_en, cp_empty {
            // Read monitor emits r_en=0 only during reset when empty=1.
            ignore_bins idle_not_empty = binsof(cp_r_en) intersect {1'b0} && binsof(cp_empty) intersect {1'b0};
        }

        cp_underflow_pulse : coverpoint cur_rxtn.underflow {
            bins udf_zero = {1'b0};
            bins udf_one  = {1'b1};
        }

        cp_rd_data_pat : coverpoint cur_rxtn.dout {
            bins all_zeros = {'0};
            bins all_ones  = {{`FIFO_DATA_W{1'b1}}};
            bins alt_aa    = {`FIFO_DATA_W'('hAA)};
            bins alt_55    = {`FIFO_DATA_W'('h55)};
            bins walk_bits = {
                `FIFO_DATA_W'('h01), `FIFO_DATA_W'('h02), `FIFO_DATA_W'('h04), `FIFO_DATA_W'('h08),
                `FIFO_DATA_W'('h10), `FIFO_DATA_W'('h20), `FIFO_DATA_W'('h40), `FIFO_DATA_W'('h80)
            };
            bins range_lo  = {[8'h03:8'h3F]};
            bins range_mid = {[8'h41:8'hBF]};
            bins range_hi  = {[8'hC0:8'hFE]};
        }

        cp_rd_delay : coverpoint cur_rxtn.xtn_delay {
            bins back_to_back = {0};
            bins short_gap    = {[1:2]};
            bins long_gap     = {[3:1000]};
        }
    endgroup : cg_rd

    // Covers V-plan C-06 (occupancy/sim_rw/wrap) & C-09 (clock regime)
    covergroup cg_env;
        option.per_instance = 1;

        cp_occ_zone : coverpoint occ_cnt {
            bins empty_z = {0};
            bins low_z   = {[1:(`FIFO_DEPTH/4)-1]};
            bins mid_z   = {[(`FIFO_DEPTH/4):(`FIFO_DEPTH*3/4)-1]};
            bins high_z  = {[(`FIFO_DEPTH*3/4):(`FIFO_DEPTH-1)]};
            bins full_z  = {`FIFO_DEPTH};
        }

        cp_sim_rw : coverpoint sim_rw_seen {
            bins non_sim = {1'b0};
            bins sim_rw  = {1'b1};
        }

        cx_occ_x_sim_rw : cross cp_occ_zone, cp_sim_rw {
            // Simultaneous dual-accept cannot occur at empty=0 or full=`FIFO_DEPTH boundaries.
            ignore_bins empty_sim = binsof(cp_occ_zone.empty_z) && binsof(cp_sim_rw) intersect {1'b1};
            ignore_bins full_sim  = binsof(cp_occ_zone.full_z)  && binsof(cp_sim_rw) intersect {1'b1};
        }

        cp_wrap_laps : coverpoint wrap_done {
            bins single_lap = {1'b0};
            bins multi_lap  = {1'b1};
        }

        cp_clk_regime : coverpoint sampled_clk {
            bins fast_wr_slow_rd = {CLK_FAST_WR_SLOW_RD};
            bins slow_wr_fast_rd = {CLK_SLOW_WR_FAST_RD};
            bins equal_skew      = {CLK_EQUAL_SKEW};
        }
    endgroup : cg_env

    // Covers V-plan C-10 (Stretch goals, isolated so Minimum suite tracks 100% cleanly)
    covergroup cg_stretch;
        option.per_instance = 1;

        cp_mid_rst : coverpoint saw_mid_rst {
            bins mid_reset_recovered = {1'b1};
        }
        cp_geom_w : coverpoint geom_data_w {
            bins w8  = {8};
            bins w16 = {16};
            bins w32 = {32};
        }
    endgroup : cg_stretch

    //--------------------------------------------------------------------------
    // Extern method prototypes
    //--------------------------------------------------------------------------
    extern function new(string name = "fifo_coverage", uvm_component parent = null);
    extern function void build_phase(uvm_phase phase);
    extern function void write_wr(fifo_wr_xtn t);
    extern function void write_rd(fifo_rd_xtn t);
    extern function void report_phase(uvm_phase phase);

endclass : fifo_coverage

//----------------- new method -------------------//
function fifo_coverage::new(string name = "fifo_coverage", uvm_component parent = null);
    super.new(name, parent);
    wr_imp     = new("wr_imp", this);
    rd_imp     = new("rd_imp", this);
    cg_wr      = new();
    cg_rd      = new();
    cg_env     = new();
    cg_stretch = new();
endfunction : new

//----------------- build_phase method -------------------//
function void fifo_coverage::build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(fifo_env_config)::get(this, "", "fifo_env_config", m_cfg)) begin
        `uvm_fatal("FIFO_COVERAGE", "cannot get() m_cfg from uvm_config_db. Have you set() it?")
    end
    sampled_clk = m_cfg.clk_regime;
endfunction : build_phase

//----------------- write_wr method -------------------//
function void fifo_coverage::write_wr(fifo_wr_xtn t);
    cur_wxtn = t;
    if (!t.w_res) begin
        if (saw_rst_low && (occ_cnt > 0)) begin
            saw_mid_rst = 1'b1;
        end
        saw_rst_low = 1'b1;
        occ_cnt     = 0;
        total_wr    = 0;
        wr_active   = 1'b0;
        rd_active   = 1'b0;
        sim_rw_seen = 1'b0;
        cg_stretch.sample();
    end else if (t.w_en && !t.full) begin
        wr_active   = 1'b1;
        sim_rw_seen = (wr_active && rd_active && (occ_cnt > 0) && (occ_cnt < `FIFO_DEPTH));
        occ_cnt++;
        total_wr++;
        if (total_wr >= (2 * `FIFO_DEPTH)) begin
            wrap_done = 1'b1;
        end
    end else begin
        wr_active   = 1'b0;
        sim_rw_seen = 1'b0;
    end
    cg_wr.sample();
    cg_env.sample();
endfunction : write_wr

//----------------- write_rd method -------------------//
function void fifo_coverage::write_rd(fifo_rd_xtn t);
    cur_rxtn = t;
    if (!t.r_res) begin
        occ_cnt     = 0;
        rd_active   = 1'b0;
        sim_rw_seen = 1'b0;
    end else if (t.r_en && !t.empty && (occ_cnt > 0)) begin
        rd_active   = 1'b1;
        sim_rw_seen = (wr_active && rd_active && (occ_cnt > 0) && (occ_cnt < `FIFO_DEPTH));
        occ_cnt--;
    end else begin
        rd_active   = 1'b0;
        sim_rw_seen = 1'b0;
    end
    cg_rd.sample();
    cg_env.sample();
endfunction : write_rd

//----------------- report_phase method -------------------//
function void fifo_coverage::report_phase(uvm_phase phase);
    `uvm_info("COV_SUMMARY",
              $sformatf("MinCov: wr=%.1f%% rd=%.1f%% env=%.1f%% | StretchCov: stretch=%.1f%%",
                        cg_wr.get_inst_coverage(),
                        cg_rd.get_inst_coverage(),
                        cg_env.get_inst_coverage(),
                        cg_stretch.get_inst_coverage()),
              UVM_LOW)
endfunction : report_phase
