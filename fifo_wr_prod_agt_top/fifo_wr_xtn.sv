// =============================================================================
// File    : fifo_wr_xtn.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Write-producer sequence item holding din, w_en, knobs, and flags.
// =============================================================================

class fifo_wr_xtn extends uvm_sequence_item;

    `uvm_object_utils(fifo_wr_xtn)

    //--------------------------------------------------------------------------
    // Stimulus fields (rand)
    //--------------------------------------------------------------------------
    rand bit                    w_en;
    rand bit [`FIFO_DATA_W-1:0] din;

    //--------------------------------------------------------------------------
    // Observed fields (non-rand, populated by driver/monitor)
    //--------------------------------------------------------------------------
    bit                         w_res;
    bit                         full;
    bit                         overflow;

    //--------------------------------------------------------------------------
    // Control knobs (rand)
    //--------------------------------------------------------------------------
    rand wr_xtn_e               xtn_type;
    rand int unsigned           xtn_delay;

    //--------------------------------------------------------------------------
    // Constraints
    //--------------------------------------------------------------------------
    // Keep xtn_type weighted toward valid traffic while injecting overflow fault & idle gaps.
    constraint c_xtn_type_dist {
        xtn_type dist {
            WR_GOOD    := 75,
            WR_BAD_OVF := 15,
            WR_IDLE    := 10
        };
    }

    // Drive w_en active for GOOD/BAD_OVF writes and low for explicit IDLE cycles.
    constraint c_valid_w_en {
        (xtn_type == WR_IDLE) -> (w_en == 1'b0);
        (xtn_type != WR_IDLE) -> (w_en == 1'b1);
    }

    // Bound pre-item idle cycles so drivers can hit zero, short, and long gaps.
    constraint c_delay_range {
        xtn_delay inside {[0:`FIFO_MAX_DELAY]};
        xtn_delay dist {
            0                   := 40,
            [1:2]               := 35,
            [3:`FIFO_MAX_DELAY] := 25
        };
    }

    // Bias din toward corner patterns alongside uniform byte values for coverage.
    constraint c_data_dist {
        din dist {
            8'h00 := 5,
            8'hFF := 5,
            8'hAA := 5,
            8'h55 := 5,
            8'h01 := 2,
            8'h02 := 2,
            8'h04 := 2,
            8'h08 := 2,
            8'h10 := 2,
            8'h20 := 2,
            8'h40 := 2,
            8'h80 := 2,
            [8'h00:8'hFF] :/ 64
        };
    }

    //--------------------------------------------------------------------------
    // Extern method prototypes
    //--------------------------------------------------------------------------
    extern function new(string name = "fifo_wr_xtn");
    extern function void do_copy(uvm_object rhs);
    extern function bit do_compare(uvm_object rhs, uvm_comparer comparer);
    extern function void do_print(uvm_printer printer);

endclass : fifo_wr_xtn

//----------------- new method -------------------//
function fifo_wr_xtn::new(string name = "fifo_wr_xtn");
    super.new(name);
    w_res     = 1'b1;
    full      = 1'b0;
    overflow  = 1'b0;
    xtn_type  = WR_GOOD;
    xtn_delay = 0;
endfunction : new

//----------------- do_copy method -------------------//
function void fifo_wr_xtn::do_copy(uvm_object rhs);
    fifo_wr_xtn rhs_;
    if (!$cast(rhs_, rhs)) begin
        `uvm_fatal("DO_COPY", "Cast failed: rhs is not of type fifo_wr_xtn")
    end
    super.do_copy(rhs);
    this.w_en      = rhs_.w_en;
    this.din       = rhs_.din;
    this.w_res     = rhs_.w_res;
    this.full      = rhs_.full;
    this.overflow  = rhs_.overflow;
    this.xtn_type  = rhs_.xtn_type;
    this.xtn_delay = rhs_.xtn_delay;
endfunction : do_copy

//----------------- do_compare method -------------------//
function bit fifo_wr_xtn::do_compare(uvm_object rhs, uvm_comparer comparer);
    fifo_wr_xtn rhs_;
    if (!$cast(rhs_, rhs)) begin
        return 1'b0;
    end
    return (super.do_compare(rhs, comparer) &&
            (this.w_res    == rhs_.w_res) &&
            (this.w_en     == rhs_.w_en) &&
            (this.din      == rhs_.din) &&
            (this.full     == rhs_.full) &&
            (this.overflow == rhs_.overflow));
endfunction : do_compare

//----------------- do_print method -------------------//
function void fifo_wr_xtn::do_print(uvm_printer printer);
    super.do_print(printer);
    // Print every field: knobs, stimulus, and observed state (Part 6.7).
    printer.print_generic("xtn_type", "wr_xtn_e", $bits(xtn_type), xtn_type.name());
    printer.print_field("xtn_delay", xtn_delay, $bits(xtn_delay), UVM_DEC);
    printer.print_field("w_res",     w_res,     1,                UVM_BIN);
    printer.print_field("w_en",      w_en,      1,                UVM_BIN);
    printer.print_field("din",       din,       `FIFO_DATA_W,     UVM_HEX);
    printer.print_field("full",      full,      1,                UVM_BIN);
    printer.print_field("overflow",  overflow,  1,                UVM_BIN);
endfunction : do_print
