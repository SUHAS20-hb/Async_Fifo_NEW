//------------------------------------------------------------------------------
// File        : tests/fifo_rd_burst_seq.sv
// Description : Reusable read-side UVM sequence driving back-to-back or spaced
//               read requests on fifo_rd_sequencer.
//------------------------------------------------------------------------------
`ifndef FIFO_RD_BURST_SEQ_SV
`define FIFO_RD_BURST_SEQ_SV

class fifo_rd_burst_seq extends uvm_sequence #(fifo_rd_seq_item);

    `uvm_object_utils(fifo_rd_burst_seq)

    int unsigned num_reads  = 16;
    bit          force_r_en = 1'b1;
    int unsigned min_idle   = 0;
    int unsigned max_idle   = 0;

    function new(string name = "fifo_rd_burst_seq");
        super.new(name);
    endfunction : new

    task body();
        for (int unsigned i = 0; i < num_reads; i++) begin
            fifo_rd_seq_item req;
            req = fifo_rd_seq_item::type_id::create($sformatf("rd_req_%0d", i));

            start_item(req);
            if (!req.randomize() with {
                idle_cycles inside {[local::min_idle : local::max_idle]};
                (local::force_r_en == 1'b0) || (r_en == 1'b1);
            }) begin
                `uvm_fatal("RAND_FAIL", "fifo_rd_burst_seq randomization failed")
            end
            finish_item(req);
        end
    endtask : body

endclass : fifo_rd_burst_seq

`endif // FIFO_RD_BURST_SEQ_SV
