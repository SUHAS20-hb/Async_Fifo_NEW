//------------------------------------------------------------------------------
// File        : tb/fifo_rd_seq_item.sv
// Description : Read-domain UVM transaction item for async_fifo.
//               Used both by read sequences (stimulus) and fifo_rd_monitor
//               (observed handshake, empty flag, and 1-cycle registered dout).
//------------------------------------------------------------------------------
`ifndef FIFO_RD_SEQ_ITEM_SV
`define FIFO_RD_SEQ_ITEM_SV

`ifndef FIFO_DATA_WIDTH
  `define FIFO_DATA_WIDTH 8
`endif

class fifo_rd_seq_item extends uvm_sequence_item;

    // Stimulus fields driven onto fifo_rd_if (2-state so TB never drives X).
    rand bit          r_en;
    rand int unsigned idle_cycles;

    // Observation fields populated by fifo_rd_monitor (4-state fields keep any
    // X/Z faults visible). 'accepted' means dout holds valid data latched one
    // fr_clk cycle after (r_en && !empty).
    logic [`FIFO_DATA_WIDTH-1:0] dout;
    logic                        empty;
    logic                        underflow;
    bit                          accepted;
    bit                          attempted_empty;
    bit                          is_reset;
    time                         sample_time;

    constraint c_idle_bounds {
        idle_cycles inside {[0:5]};
    }

    `uvm_object_utils(fifo_rd_seq_item)

    function new(string name = "fifo_rd_seq_item");
        super.new(name);
    endfunction : new

    function void do_copy(uvm_object rhs);
        fifo_rd_seq_item rhs_item;
        super.do_copy(rhs);
        if (!$cast(rhs_item, rhs)) begin
            `uvm_fatal("CAST_ERR", "fifo_rd_seq_item::do_copy cast failed")
        end
        r_en            = rhs_item.r_en;
        idle_cycles     = rhs_item.idle_cycles;
        dout            = rhs_item.dout;
        empty           = rhs_item.empty;
        underflow       = rhs_item.underflow;
        accepted        = rhs_item.accepted;
        attempted_empty = rhs_item.attempted_empty;
        is_reset        = rhs_item.is_reset;
        sample_time     = rhs_item.sample_time;
    endfunction : do_copy

    function bit do_compare(uvm_object rhs, uvm_comparer comparer);
        fifo_rd_seq_item rhs_item;
        if (!$cast(rhs_item, rhs)) return 1'b0;
        return (super.do_compare(rhs, comparer) &&
                (r_en            === rhs_item.r_en)            &&
                (dout            === rhs_item.dout)            &&
                (empty           === rhs_item.empty)           &&
                (underflow       === rhs_item.underflow)       &&
                (accepted        === rhs_item.accepted)        &&
                (attempted_empty === rhs_item.attempted_empty) &&
                (is_reset        === rhs_item.is_reset));
    endfunction : do_compare

    function string convert2string();
        return $sformatf(
            "RD{r_en=%0b dout=0x%0h empty=%0b udf=%0b accepted=%0b emp_try=%0b rst=%0b idle=%0d t=%0t}",
            r_en, dout, empty, underflow, accepted, attempted_empty, is_reset, idle_cycles, sample_time
        );
    endfunction : convert2string

endclass : fifo_rd_seq_item

`endif // FIFO_RD_SEQ_ITEM_SV
