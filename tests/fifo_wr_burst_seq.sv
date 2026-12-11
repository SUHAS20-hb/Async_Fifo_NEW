//------------------------------------------------------------------------------
// File        : tests/fifo_wr_burst_seq.sv
// Description : Reusable write-side UVM sequence supporting deterministic,
//               corner-pattern (C-09), fixed, and constrained-random bursts.
//------------------------------------------------------------------------------
`ifndef FIFO_WR_BURST_SEQ_SV
`define FIFO_WR_BURST_SEQ_SV

class fifo_wr_burst_seq extends uvm_sequence #(fifo_wr_seq_item);

    `uvm_object_utils(fifo_wr_burst_seq)

    typedef enum int {
        MODE_INCR    = 0,
        MODE_CORNERS = 1,
        MODE_RANDOM  = 2,
        MODE_FIXED   = 3
    } wr_mode_e;

    int unsigned                 num_writes = 16;
    wr_mode_e                    mode       = MODE_INCR;
    bit [`FIFO_DATA_WIDTH-1:0]   fixed_val  = '0;
    bit                          force_w_en = 1'b1;
    int unsigned                 min_idle   = 0;
    int unsigned                 max_idle   = 0;

    function new(string name = "fifo_wr_burst_seq");
        super.new(name);
    endfunction : new

    protected function bit [`FIFO_DATA_WIDTH-1:0] corner_value(int unsigned idx);
        bit [`FIFO_DATA_WIDTH-1:0] aa_pat;
        bit [`FIFO_DATA_WIDTH-1:0] p55_pat;
        int unsigned               walk1_end;
        int unsigned               walk0_end;

        for (int i = 0; (i + 8) <= `FIFO_DATA_WIDTH; i += 8) begin
            aa_pat[i +: 8]  = 8'hAA;
            p55_pat[i +: 8] = 8'h55;
        end

        walk1_end = 4 + `FIFO_DATA_WIDTH;
        walk0_end = walk1_end + `FIFO_DATA_WIDTH;

        if (idx == 0) return '0;
        if (idx == 1) return {`FIFO_DATA_WIDTH{1'b1}};
        if (idx == 2) return aa_pat;
        if (idx == 3) return p55_pat;
        if (idx < walk1_end) return ({{(`FIFO_DATA_WIDTH-1){1'b0}}, 1'b1} << (idx - 4));
        if (idx < walk0_end) return ~({{(`FIFO_DATA_WIDTH-1){1'b0}}, 1'b1} << (idx - walk1_end));
        return $urandom();
    endfunction : corner_value

    task body();
        for (int unsigned i = 0; i < num_writes; i++) begin
            fifo_wr_seq_item req;
            req = fifo_wr_seq_item::type_id::create($sformatf("wr_req_%0d", i));

            start_item(req);
            if (!req.randomize() with {
                idle_cycles inside {[local::min_idle : local::max_idle]};
                (local::force_w_en == 1'b0) || (w_en == 1'b1);
            }) begin
                `uvm_fatal("RAND_FAIL", "fifo_wr_burst_seq randomization failed")
            end

            case (mode)
                MODE_INCR    : req.din = (`FIFO_DATA_WIDTH'(i + 1) * `FIFO_DATA_WIDTH'(8'h11)) ^ `FIFO_DATA_WIDTH'(i);
                MODE_CORNERS : req.din = corner_value(i);
                MODE_FIXED   : req.din = fixed_val;
                default      : ; // Keep randomized din
            endcase
            finish_item(req);
        end
    endtask : body

endclass : fifo_wr_burst_seq

`endif // FIFO_WR_BURST_SEQ_SV
