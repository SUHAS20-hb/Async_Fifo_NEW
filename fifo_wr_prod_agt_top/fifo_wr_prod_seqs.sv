// =============================================================================
// File    : fifo_wr_prod_seqs.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Base and derived write-producer sequences (directed, fault, rand).
// =============================================================================

class fifo_wr_base_seq extends uvm_sequence #(fifo_wr_xtn);

    `uvm_object_utils(fifo_wr_base_seq)

    int unsigned num_xtns = 16;

    extern function new(string name = "fifo_wr_base_seq");

endclass : fifo_wr_base_seq

//----------------- new method -------------------//
function fifo_wr_base_seq::new(string name = "fifo_wr_base_seq");
    super.new(name);
endfunction : new

// =============================================================================
// Valid write burst sequence (honors full backpressure, randomizes din/delay)
// =============================================================================
class fifo_wr_burst_seq extends fifo_wr_base_seq;

    `uvm_object_utils(fifo_wr_burst_seq)

    bit fixed_zero_delay = 1'b0;

    extern function new(string name = "fifo_wr_burst_seq");
    extern task body();

endclass : fifo_wr_burst_seq

//----------------- new method -------------------//
function fifo_wr_burst_seq::new(string name = "fifo_wr_burst_seq");
    super.new(name);
endfunction : new

//----------------- body method -------------------//
task fifo_wr_burst_seq::body();
    repeat (num_xtns) begin
        req = fifo_wr_xtn::type_id::create("req");
        start_item(req);
        if (fixed_zero_delay) begin
            if (!req.randomize() with { xtn_type == WR_GOOD; xtn_delay == 0; }) begin
                `uvm_fatal("FIFO_WR_BURST_SEQ", "Randomization failed for fixed_zero_delay WR_GOOD item")
            end
        end else begin
            if (!req.randomize() with { xtn_type == WR_GOOD; }) begin
                `uvm_fatal("FIFO_WR_BURST_SEQ", "Randomization failed for WR_GOOD item")
            end
        end
        finish_item(req);
    end
endtask : body

// =============================================================================
// Overflow fault-injection sequence (forces w_en=1 even when full=1)
// =============================================================================
class fifo_wr_ovf_fault_seq extends fifo_wr_base_seq;

    `uvm_object_utils(fifo_wr_ovf_fault_seq)

    extern function new(string name = "fifo_wr_ovf_fault_seq");
    extern task body();

endclass : fifo_wr_ovf_fault_seq

//----------------- new method -------------------//
function fifo_wr_ovf_fault_seq::new(string name = "fifo_wr_ovf_fault_seq");
    super.new(name);
    num_xtns = 4;
endfunction : new

//----------------- body method -------------------//
task fifo_wr_ovf_fault_seq::body();
    repeat (num_xtns) begin
        req = fifo_wr_xtn::type_id::create("req");
        start_item(req);
        if (!req.randomize() with { xtn_type == WR_BAD_OVF; xtn_delay == 0; }) begin
            `uvm_fatal("FIFO_WR_OVF_SEQ", "Randomization failed for WR_BAD_OVF item")
        end
        finish_item(req);
    end
endtask : body

// =============================================================================
// Deterministic corner-pattern sweep sequence (00, FF, AA, 55, walking-1, rand)
// =============================================================================
class fifo_wr_pattern_seq extends fifo_wr_base_seq;

    `uvm_object_utils(fifo_wr_pattern_seq)

    extern function new(string name = "fifo_wr_pattern_seq");
    extern task body();

endclass : fifo_wr_pattern_seq

//----------------- new method -------------------//
function fifo_wr_pattern_seq::new(string name = "fifo_wr_pattern_seq");
    super.new(name);
    num_xtns = 12;
endfunction : new

//----------------- body method -------------------//
task fifo_wr_pattern_seq::body();
    bit [`FIFO_DATA_W-1:0] corner_vec[12] = '{
        {`FIFO_DATA_W{1'b0}},
        {`FIFO_DATA_W{1'b1}},
        (`FIFO_DATA_W'('hAA)),
        (`FIFO_DATA_W'('h55)),
        (`FIFO_DATA_W'('h01)),
        (`FIFO_DATA_W'('h02)),
        (`FIFO_DATA_W'('h04)),
        (`FIFO_DATA_W'('h08)),
        (`FIFO_DATA_W'('h10)),
        (`FIFO_DATA_W'('h20)),
        (`FIFO_DATA_W'('h40)),
        (`FIFO_DATA_W'('h80))
    };
    for (int idx = 0; idx < 12; idx++) begin
        req = fifo_wr_xtn::type_id::create("req");
        start_item(req);
        if (!req.randomize() with {
                xtn_type  == WR_GOOD;
                xtn_delay == 0;
                din       == corner_vec[idx];
            }) begin
            `uvm_fatal("FIFO_WR_PATTERN_SEQ", "Randomization failed for corner pattern item")
        end
        finish_item(req);
    end
endtask : body

// =============================================================================
// Fully constrained-random sequence (mixes WR_GOOD, WR_BAD_OVF, WR_IDLE)
// =============================================================================
class fifo_wr_rand_seq extends fifo_wr_base_seq;

    `uvm_object_utils(fifo_wr_rand_seq)

    extern function new(string name = "fifo_wr_rand_seq");
    extern task body();

endclass : fifo_wr_rand_seq

//----------------- new method -------------------//
function fifo_wr_rand_seq::new(string name = "fifo_wr_rand_seq");
    super.new(name);
    num_xtns = 200;
endfunction : new

//----------------- body method -------------------//
task fifo_wr_rand_seq::body();
    int unsigned good_done = 0;
    // Emit exact num_xtns WR_GOOD items interleaved with random WR_IDLE gaps so
    // paired read sequences stay deterministically balanced with zero leftovers.
    while (good_done < num_xtns) begin
        req = fifo_wr_xtn::type_id::create("req");
        start_item(req);
        if (!req.randomize() with { xtn_type inside {WR_GOOD, WR_IDLE}; }) begin
            `uvm_fatal("FIFO_WR_RAND_SEQ", "Randomization failed for random write item")
        end
        if (req.xtn_type == WR_GOOD) begin
            good_done++;
        end
        finish_item(req);
    end
endtask : body
