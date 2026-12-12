// =============================================================================
// File    : fifo_virtual_seqs.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Base and scenario virtual sequences coordinating write and read agents.
// =============================================================================

class fifo_vbase_seq extends uvm_sequence #(uvm_sequence_item);

    `uvm_object_utils(fifo_vbase_seq)

    //--------------------------------------------------------------------------
    // Handles copied from virtual sequencer
    //--------------------------------------------------------------------------
    fifo_virtual_sequencer vseqrh;
    fifo_wr_prod_sequencer wr_seqrh[];
    fifo_rd_cons_sequencer rd_seqrh[];
    fifo_env_config        m_cfg;

    extern function new(string name = "fifo_vbase_seq");
    extern task body();

endclass : fifo_vbase_seq

//----------------- new method -------------------//
function fifo_vbase_seq::new(string name = "fifo_vbase_seq");
    super.new(name);
endfunction : new

//----------------- body method -------------------//
task fifo_vbase_seq::body();
    if (!$cast(vseqrh, m_sequencer)) begin
        `uvm_fatal("FIFO_VBASE_SEQ", "Failed to cast m_sequencer to fifo_virtual_sequencer")
    end
    if (!uvm_config_db#(fifo_env_config)::get(null, get_full_name(), "fifo_env_config", m_cfg)) begin
        m_cfg = vseqrh.m_cfg;
    end
    if (m_cfg == null) begin
        `uvm_fatal("FIFO_VBASE_SEQ", "m_cfg handle is null")
    end
    wr_seqrh = new[m_cfg.no_of_duts];
    rd_seqrh = new[m_cfg.no_of_duts];
    foreach (wr_seqrh[i]) begin
        wr_seqrh[i] = vseqrh.wr_seqrh[i];
        rd_seqrh[i] = vseqrh.rd_seqrh[i];
    end
endtask : body

// =============================================================================
// Reset verification virtual sequence (F-01)
// =============================================================================
class fifo_reset_vseq extends fifo_vbase_seq;

    `uvm_object_utils(fifo_reset_vseq)
    extern function new(string name = "fifo_reset_vseq");
    extern task body();

endclass : fifo_reset_vseq

function fifo_reset_vseq::new(string name = "fifo_reset_vseq");
    super.new(name);
endfunction : new

task fifo_reset_vseq::body();
    super.body();
    // Wait post-reset idle period, then perform 4 sanity transfers to confirm clean release.
    #200ns;
    begin
        fifo_wr_burst_seq wseq = fifo_wr_burst_seq::type_id::create("wseq");
        fifo_rd_burst_seq rseq = fifo_rd_burst_seq::type_id::create("rseq");
        wseq.num_xtns = 4;
        rseq.num_xtns = 4;
        wseq.start(wr_seqrh[0]);
        rseq.start(rd_seqrh[0]);
    end
endtask : body

// =============================================================================
// Gate G3 Smoke virtual sequence (F-02): 16 writes followed by 16 reads
// =============================================================================
class fifo_smoke_rw_vseq extends fifo_vbase_seq;

    `uvm_object_utils(fifo_smoke_rw_vseq)
    extern function new(string name = "fifo_smoke_rw_vseq");
    extern task body();

endclass : fifo_smoke_rw_vseq

function fifo_smoke_rw_vseq::new(string name = "fifo_smoke_rw_vseq");
    super.new(name);
endfunction : new

task fifo_smoke_rw_vseq::body();
    fifo_wr_burst_seq wseq;
    fifo_rd_burst_seq rseq;
    super.body();
    wseq = fifo_wr_burst_seq::type_id::create("wseq");
    rseq = fifo_rd_burst_seq::type_id::create("rseq");
    wseq.num_xtns = 16;
    rseq.num_xtns = 16;
    wseq.start(wr_seqrh[0]);
    rseq.start(rd_seqrh[0]);
endtask : body

// =============================================================================
// Full & Overflow Fault virtual sequence (F-03, F-08)
// =============================================================================
class fifo_full_overflow_vseq extends fifo_vbase_seq;

    `uvm_object_utils(fifo_full_overflow_vseq)
    extern function new(string name = "fifo_full_overflow_vseq");
    extern task body();

endclass : fifo_full_overflow_vseq

function fifo_full_overflow_vseq::new(string name = "fifo_full_overflow_vseq");
    super.new(name);
endfunction : new

task fifo_full_overflow_vseq::body();
    fifo_wr_burst_seq     wfill;
    fifo_wr_ovf_fault_seq wovf;
    fifo_rd_burst_seq     rdrain;
    super.body();

    wfill  = fifo_wr_burst_seq::type_id::create("wfill");
    wovf   = fifo_wr_ovf_fault_seq::type_id::create("wovf");
    rdrain = fifo_rd_burst_seq::type_id::create("rdrain");

    wfill.num_xtns         = `FIFO_DEPTH;
    wfill.fixed_zero_delay = 1'b1;
    wfill.start(wr_seqrh[0]);

    // Allow full flag to register, then inject 8 illegal writes while full.
    #40ns;
    wovf.num_xtns = 8;
    wovf.start(wr_seqrh[0]);

    rdrain.num_xtns         = `FIFO_DEPTH;
    rdrain.fixed_zero_delay = 1'b1;
    rdrain.start(rd_seqrh[0]);
endtask : body

// =============================================================================
// Empty & Underflow Fault virtual sequence (F-04)
// =============================================================================
class fifo_empty_underflow_vseq extends fifo_vbase_seq;

    `uvm_object_utils(fifo_empty_underflow_vseq)
    extern function new(string name = "fifo_empty_underflow_vseq");
    extern task body();

endclass : fifo_empty_underflow_vseq

function fifo_empty_underflow_vseq::new(string name = "fifo_empty_underflow_vseq");
    super.new(name);
endfunction : new

task fifo_empty_underflow_vseq::body();
    fifo_rd_udf_fault_seq rudf;
    fifo_wr_burst_seq     wseq;
    fifo_rd_burst_seq     rseq;
    super.body();

    // Verify empty underflow when dout==00, then transfer 16 words and check underflow hold.
    rudf = fifo_rd_udf_fault_seq::type_id::create("rudf");
    rudf.num_xtns = 4;
    rudf.start(rd_seqrh[0]);

    wseq = fifo_wr_burst_seq::type_id::create("wseq");
    rseq = fifo_rd_burst_seq::type_id::create("rseq");
    wseq.num_xtns = 16;
    rseq.num_xtns = 16;
    wseq.start(wr_seqrh[0]);
    rseq.start(rd_seqrh[0]);

    #100ns; // Ensure empty re-asserts cleanly after final pop
    rudf = fifo_rd_udf_fault_seq::type_id::create("rudf_post");
    rudf.num_xtns = 4;
    rudf.start(rd_seqrh[0]);
endtask : body

// =============================================================================
// Simultaneous R/W Streaming virtual sequence (F-05)
// =============================================================================
class fifo_sim_rw_vseq extends fifo_vbase_seq;

    `uvm_object_utils(fifo_sim_rw_vseq)
    extern function new(string name = "fifo_sim_rw_vseq");
    extern task body();

endclass : fifo_sim_rw_vseq

function fifo_sim_rw_vseq::new(string name = "fifo_sim_rw_vseq");
    super.new(name);
endfunction : new

task fifo_sim_rw_vseq::body();
    fifo_wr_burst_seq wpre, wstream;
    fifo_rd_burst_seq rstream;
    super.body();

    // Preload 32 words so concurrent read & write stream in mid-occupancy.
    wpre = fifo_wr_burst_seq::type_id::create("wpre");
    wpre.num_xtns         = 32;
    wpre.fixed_zero_delay = 1'b1;
    wpre.start(wr_seqrh[0]);

    wstream = fifo_wr_burst_seq::type_id::create("wstream");
    rstream = fifo_rd_burst_seq::type_id::create("rstream");
    wstream.num_xtns = 160;
    rstream.num_xtns = 192;

    fork
        wstream.start(wr_seqrh[0]);
        rstream.start(rd_seqrh[0]);
    join
endtask : body

// =============================================================================
// Wrap-Around & Corner Patterns virtual sequence (F-06, F-08)
// =============================================================================
class fifo_wraparound_vseq extends fifo_vbase_seq;

    `uvm_object_utils(fifo_wraparound_vseq)
    extern function new(string name = "fifo_wraparound_vseq");
    extern task body();

endclass : fifo_wraparound_vseq

function fifo_wraparound_vseq::new(string name = "fifo_wraparound_vseq");
    super.new(name);
endfunction : new

task fifo_wraparound_vseq::body();
    fifo_wr_pattern_seq wpat;
    fifo_wr_burst_seq   wburst;
    fifo_rd_burst_seq   rburst;
    int unsigned        total_words;
    super.body();

    total_words = (2 * `FIFO_DEPTH) + 64; // > 2*DEPTH forces >=2 MSB lap flips
    wpat = fifo_wr_pattern_seq::type_id::create("wpat");
    wpat.start(wr_seqrh[0]);

    wburst = fifo_wr_burst_seq::type_id::create("wburst");
    rburst = fifo_rd_burst_seq::type_id::create("rburst");
    wburst.num_xtns         = total_words - 12;
    wburst.fixed_zero_delay = 1'b1;
    rburst.num_xtns         = total_words;
    rburst.fixed_zero_delay = 1'b1;

    fork
        wburst.start(wr_seqrh[0]);
        rburst.start(rd_seqrh[0]);
    join
endtask : body

// =============================================================================
// Asynchronous Clocks virtual sequence (F-07)
// =============================================================================
class fifo_async_clocks_vseq extends fifo_vbase_seq;

    `uvm_object_utils(fifo_async_clocks_vseq)
    extern function new(string name = "fifo_async_clocks_vseq");
    extern task body();

endclass : fifo_async_clocks_vseq

function fifo_async_clocks_vseq::new(string name = "fifo_async_clocks_vseq");
    super.new(name);
endfunction : new

task fifo_async_clocks_vseq::body();
    fifo_wr_burst_seq wseq;
    fifo_rd_burst_seq rseq;
    super.body();

    wseq = fifo_wr_burst_seq::type_id::create("wseq");
    rseq = fifo_rd_burst_seq::type_id::create("rseq");
    wseq.num_xtns = 96;
    rseq.num_xtns = 96;
    fork
        wseq.start(wr_seqrh[0]);
        rseq.start(rd_seqrh[0]);
    join
endtask : body

// =============================================================================
// Full Random Stress virtual sequence (closes C-02..C-09 across seeds)
// =============================================================================
class fifo_rand_stress_vseq extends fifo_vbase_seq;

    `uvm_object_utils(fifo_rand_stress_vseq)
    extern function new(string name = "fifo_rand_stress_vseq");
    extern task body();

endclass : fifo_rand_stress_vseq

function fifo_rand_stress_vseq::new(string name = "fifo_rand_stress_vseq");
    super.new(name);
endfunction : new

task fifo_rand_stress_vseq::body();
    fifo_wr_pattern_seq   wpat;
    fifo_wr_burst_seq     wfill;
    fifo_wr_ovf_fault_seq wovf;
    fifo_wr_rand_seq      wrand;
    fifo_rd_rand_seq      rrand;
    fifo_rd_burst_seq     rdrain;
    fifo_rd_udf_fault_seq rudf;
    super.body();

    // 1. Trigger empty underflow + corner patterns
    rudf = fifo_rd_udf_fault_seq::type_id::create("rudf_pre");
    rudf.num_xtns = 4;
    rudf.start(rd_seqrh[0]);

    wpat = fifo_wr_pattern_seq::type_id::create("wpat");
    wpat.start(wr_seqrh[0]);

    // 2. Hit full & overflow fault bin cleanly, then drain
    wfill = fifo_wr_burst_seq::type_id::create("wfill");
    wfill.num_xtns         = `FIFO_DEPTH - 12;
    wfill.fixed_zero_delay = 1'b1;
    wfill.start(wr_seqrh[0]);

    #40ns;
    wovf = fifo_wr_ovf_fault_seq::type_id::create("wovf");
    wovf.num_xtns = 6;
    wovf.start(wr_seqrh[0]);

    rdrain = fifo_rd_burst_seq::type_id::create("rdrain");
    rdrain.num_xtns         = `FIFO_DEPTH;
    rdrain.fixed_zero_delay = 1'b1;
    rdrain.start(rd_seqrh[0]);

    // 3. Long random concurrent multi-lap stress with balanced good-item counts
    wrand = fifo_wr_rand_seq::type_id::create("wrand");
    rrand = fifo_rd_rand_seq::type_id::create("rrand");
    wrand.num_xtns = (2 * `FIFO_DEPTH) + 32;
    rrand.num_xtns = (2 * `FIFO_DEPTH) + 32;
    fork
        wrand.start(wr_seqrh[0]);
        rrand.start(rd_seqrh[0]);
    join
endtask : body

// =============================================================================
// Stretch virtual sequences (F-09 Parameter Sweep & F-10 Mid-Operation Reset)
// =============================================================================
class fifo_param_sweep_vseq extends fifo_vbase_seq;

    `uvm_object_utils(fifo_param_sweep_vseq)
    extern function new(string name = "fifo_param_sweep_vseq");
    extern task body();

endclass : fifo_param_sweep_vseq

function fifo_param_sweep_vseq::new(string name = "fifo_param_sweep_vseq");
    super.new(name);
endfunction : new

task fifo_param_sweep_vseq::body();
    fifo_wr_burst_seq wseq;
    fifo_rd_burst_seq rseq;
    super.body();

    wseq = fifo_wr_burst_seq::type_id::create("wseq");
    rseq = fifo_rd_burst_seq::type_id::create("rseq");
    wseq.num_xtns         = `FIFO_DEPTH * 2;
    rseq.num_xtns         = `FIFO_DEPTH * 2;
    wseq.fixed_zero_delay = 1'b1;
    fork
        wseq.start(wr_seqrh[0]);
        rseq.start(rd_seqrh[0]);
    join
endtask : body

class fifo_mid_reset_vseq extends fifo_vbase_seq;

    `uvm_object_utils(fifo_mid_reset_vseq)
    extern function new(string name = "fifo_mid_reset_vseq");
    extern task body();

endclass : fifo_mid_reset_vseq

function fifo_mid_reset_vseq::new(string name = "fifo_mid_reset_vseq");
    super.new(name);
endfunction : new

task fifo_mid_reset_vseq::body();
    fifo_wr_burst_seq wseq_pre, wseq_post;
    fifo_rd_burst_seq rseq_post;
    uvm_event         mid_rst_req;
    uvm_event         mid_rst_done;
    super.body();

    mid_rst_req  = uvm_event_pool::get_global_pool().get("MID_RESET_REQ");
    mid_rst_done = uvm_event_pool::get_global_pool().get("MID_RESET_DONE");

    // Populate 20 words, then trigger synchronized reset in top.sv via uvm_event.
    wseq_pre = fifo_wr_burst_seq::type_id::create("wseq_pre");
    wseq_pre.num_xtns         = 20;
    wseq_pre.fixed_zero_delay = 1'b1;
    wseq_pre.start(wr_seqrh[0]);

    mid_rst_req.trigger();
    mid_rst_done.wait_trigger();

    wseq_post = fifo_wr_burst_seq::type_id::create("wseq_post");
    rseq_post = fifo_rd_burst_seq::type_id::create("rseq_post");
    wseq_post.num_xtns = 24;
    rseq_post.num_xtns = 24;
    wseq_post.start(wr_seqrh[0]);
    rseq_post.start(rd_seqrh[0]);
endtask : body
