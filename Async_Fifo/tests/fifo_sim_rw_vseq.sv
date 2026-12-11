//------------------------------------------------------------------------------
// File        : tests/fifo_sim_rw_vseq.sv
// Description : Virtual sequence orchestrating optional prefill, concurrent
//               write/read streaming on wr_sqr and rd_sqr, and post-traffic
//               cleanup. Used by wraparound, async clock, and stress tests.
//------------------------------------------------------------------------------
`ifndef FIFO_SIM_RW_VSEQ_SV
`define FIFO_SIM_RW_VSEQ_SV

class fifo_sim_rw_vseq extends uvm_sequence;

    `uvm_object_utils(fifo_sim_rw_vseq)
    `uvm_declare_p_sequencer(fifo_vsequencer)

    int unsigned                 prefill_writes = 0;
    int unsigned                 sim_writes     = 64;
    int unsigned                 sim_reads      = 64;
    fifo_wr_burst_seq::wr_mode_e wr_mode        = fifo_wr_burst_seq::MODE_RANDOM;
    bit                          force_w_en     = 1'b1;
    bit                          force_r_en     = 1'b1;
    int unsigned                 wr_min_idle    = 0;
    int unsigned                 wr_max_idle    = 0;
    int unsigned                 rd_min_idle    = 0;
    int unsigned                 rd_max_idle    = 0;

    function new(string name = "fifo_sim_rw_vseq");
        super.new(name);
    endfunction : new

    task body();
        fifo_wr_burst_seq pre_seq;
        fifo_wr_burst_seq wr_seq;
        fifo_rd_burst_seq rd_seq;

        // Optional prefill establishes target FIFO occupancy (near-empty/mid/near-full)
        // before launching simultaneous read and write streams.
        if (prefill_writes > 0) begin
            pre_seq             = fifo_wr_burst_seq::type_id::create("pre_seq");
            pre_seq.num_writes  = prefill_writes;
            pre_seq.mode        = wr_mode;
            pre_seq.force_w_en  = 1'b1;
            pre_seq.min_idle    = 0;
            pre_seq.max_idle    = 0;
            pre_seq.start(p_sequencer.wr_sqr);
        end

        wr_seq             = fifo_wr_burst_seq::type_id::create("wr_seq");
        wr_seq.num_writes  = sim_writes;
        wr_seq.mode        = wr_mode;
        wr_seq.force_w_en  = force_w_en;
        wr_seq.min_idle    = wr_min_idle;
        wr_seq.max_idle    = wr_max_idle;

        rd_seq             = fifo_rd_burst_seq::type_id::create("rd_seq");
        rd_seq.num_reads   = sim_reads;
        rd_seq.force_r_en  = force_r_en;
        rd_seq.min_idle    = rd_min_idle;
        rd_seq.max_idle    = rd_max_idle;

        fork
            if (sim_writes > 0) wr_seq.start(p_sequencer.wr_sqr);
            if (sim_reads  > 0) rd_seq.start(p_sequencer.rd_sqr);
        join
    endtask : body

endclass : fifo_sim_rw_vseq

`endif // FIFO_SIM_RW_VSEQ_SV
