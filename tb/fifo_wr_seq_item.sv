//------------------------------------------------------------------------------
// File        : tb/fifo_wr_seq_item.sv
// Description : Write-domain UVM transaction item for async_fifo.
//               Used both by write sequences (stimulus) and fifo_wr_monitor
//               (observed handshake, full flag, and reset state).
//------------------------------------------------------------------------------
`ifndef FIFO_WR_SEQ_ITEM_SV
`define FIFO_WR_SEQ_ITEM_SV

`ifndef FIFO_DATA_WIDTH
  `define FIFO_DATA_WIDTH 8
`endif

class fifo_wr_seq_item extends uvm_sequence_item;

    // Stimulus fields driven onto fifo_wr_if (2-state so TB never drives X).
    rand bit                        w_en;
    rand bit [`FIFO_DATA_WIDTH-1:0] din;
    rand int unsigned               idle_cycles;

    // Observation fields populated by fifo_wr_monitor (4-state 'full'/'overflow'
    // keep any X/Z faults visible for scoreboard/coverage checks).
    logic                           full;
    logic                           overflow;
    bit                             accepted;
    bit                             is_reset;
    time                            sample_time;

    constraint c_idle_bounds {
        idle_cycles inside {[0:5]};
    }

    `uvm_object_utils(fifo_wr_seq_item)

    function new(string name = "fifo_wr_seq_item");
        super.new(name);
    endfunction : new

    function void do_copy(uvm_object rhs);
        fifo_wr_seq_item rhs_item;
        super.do_copy(rhs);
        if (!$cast(rhs_item, rhs)) begin
            `uvm_fatal("CAST_ERR", "fifo_wr_seq_item::do_copy cast failed")
        end
        w_en        = rhs_item.w_en;
        din         = rhs_item.din;
        idle_cycles = rhs_item.idle_cycles;
        full        = rhs_item.full;
        overflow    = rhs_item.overflow;
        accepted    = rhs_item.accepted;
        is_reset    = rhs_item.is_reset;
        sample_time = rhs_item.sample_time;
    endfunction : do_copy

    function bit do_compare(uvm_object rhs, uvm_comparer comparer);
        fifo_wr_seq_item rhs_item;
        if (!$cast(rhs_item, rhs)) return 1'b0;
        return (super.do_compare(rhs, comparer) &&
                (w_en     === rhs_item.w_en)     &&
                (din      === rhs_item.din)      &&
                (full     === rhs_item.full)     &&
                (overflow === rhs_item.overflow) &&
                (accepted === rhs_item.accepted) &&
                (is_reset === rhs_item.is_reset));
    endfunction : do_compare

    function string convert2string();
        return $sformatf(
            "WR{w_en=%0b din=0x%0h full=%0b ovf=%0b accepted=%0b rst=%0b idle=%0d t=%0t}",
            w_en, din, full, overflow, accepted, is_reset, idle_cycles, sample_time
        );
    endfunction : convert2string

endclass : fifo_wr_seq_item

`endif // FIFO_WR_SEQ_ITEM_SV
