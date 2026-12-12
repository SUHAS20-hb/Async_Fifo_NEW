// =============================================================================
// File    : fifo_rd_cons_seqs.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Base and derived read-consumer sequences (directed, fault, rand).
// =============================================================================

class fifo_rd_base_seq extends uvm_sequence #(fifo_rd_xtn);

    `uvm_object_utils(fifo_rd_base_seq)

    int unsigned num_xtns = 16;

    extern function new(string name = "fifo_rd_base_seq");

endclass : fifo_rd_base_seq

//----------------- new method -------------------//
function fifo_rd_base_seq::new(string name = "fifo_rd_base_seq");
    super.new(name);
endfunction : new

// =============================================================================
// Valid read burst sequence (honors empty backpressure, randomizes delay)
// =============================================================================
class fifo_rd_burst_seq extends fifo_rd_base_seq;

    `uvm_object_utils(fifo_rd_burst_seq)

    bit fixed_zero_delay = 1'b0;

    extern function new(string name = "fifo_rd_burst_seq");
    extern task body();

endclass : fifo_rd_burst_seq

//----------------- new method -------------------//
function fifo_rd_burst_seq::new(string name = "fifo_rd_burst_seq");
    super.new(name);
endfunction : new

//----------------- body method -------------------//
task fifo_rd_burst_seq::body();
    repeat (num_xtns) begin
        req = fifo_rd_xtn::type_id::create("req");
        start_item(req);
        if (fixed_zero_delay) begin
            if (!req.randomize() with { xtn_type == RD_GOOD; xtn_delay == 0; }) begin
                `uvm_fatal("FIFO_RD_BURST_SEQ", "Randomization failed for fixed_zero_delay RD_GOOD item")
            end
        end else begin
            if (!req.randomize() with { xtn_type == RD_GOOD; }) begin
                `uvm_fatal("FIFO_RD_BURST_SEQ", "Randomization failed for RD_GOOD item")
            end
        end
        finish_item(req);
    end
endtask : body

// =============================================================================
// Underflow fault-injection sequence (forces r_en=1 even when empty=1)
// =============================================================================
class fifo_rd_udf_fault_seq extends fifo_rd_base_seq;

    `uvm_object_utils(fifo_rd_udf_fault_seq)

    extern function new(string name = "fifo_rd_udf_fault_seq");
    extern task body();

endclass : fifo_rd_udf_fault_seq

//----------------- new method -------------------//
function fifo_rd_udf_fault_seq::new(string name = "fifo_rd_udf_fault_seq");
    super.new(name);
    num_xtns = 4;
endfunction : new

//----------------- body method -------------------//
task fifo_rd_udf_fault_seq::body();
    repeat (num_xtns) begin
        req = fifo_rd_xtn::type_id::create("req");
        start_item(req);
        if (!req.randomize() with { xtn_type == RD_BAD_UDF; xtn_delay == 0; }) begin
            `uvm_fatal("FIFO_RD_UDF_SEQ", "Randomization failed for RD_BAD_UDF item")
        end
        finish_item(req);
    end
endtask : body

// =============================================================================
// Fully constrained-random sequence (mixes RD_GOOD, RD_BAD_UDF, RD_IDLE)
// =============================================================================
class fifo_rd_rand_seq extends fifo_rd_base_seq;

    `uvm_object_utils(fifo_rd_rand_seq)

    extern function new(string name = "fifo_rd_rand_seq");
    extern task body();

endclass : fifo_rd_rand_seq

//----------------- new method -------------------//
function fifo_rd_rand_seq::new(string name = "fifo_rd_rand_seq");
    super.new(name);
    num_xtns = 200;
endfunction : new

//----------------- body method -------------------//
task fifo_rd_rand_seq::body();
    int unsigned good_done = 0;
    // Emit exact num_xtns RD_GOOD pops interleaved with random RD_IDLE cycles
    // so paired write bursts never starve or leave dangling queue items.
    while (good_done < num_xtns) begin
        req = fifo_rd_xtn::type_id::create("req");
        start_item(req);
        if (!req.randomize() with { xtn_type inside {RD_GOOD, RD_IDLE}; }) begin
            `uvm_fatal("FIFO_RD_RAND_SEQ", "Randomization failed for random read item")
        end
        if (req.xtn_type == RD_GOOD) begin
            good_done++;
        end
        finish_item(req);
    end
endtask : body
