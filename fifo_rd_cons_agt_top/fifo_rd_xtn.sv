// =============================================================================
// File    : fifo_rd_xtn.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Read-consumer sequence item holding r_en, knobs, dout, and flags.
// =============================================================================

class fifo_rd_xtn extends uvm_sequence_item;

    `uvm_object_utils(fifo_rd_xtn)

    //--------------------------------------------------------------------------
    // Stimulus fields (rand)
    //--------------------------------------------------------------------------
    rand bit                    r_en;

    //--------------------------------------------------------------------------
    // Observed fields (non-rand, populated by monitor)
    //--------------------------------------------------------------------------
    bit                         r_res;
    bit                         empty;
    bit                         underflow;
    logic [`FIFO_DATA_W-1:0]    dout;

    //--------------------------------------------------------------------------
    // Control knobs (rand)
    //--------------------------------------------------------------------------
    rand rd_xtn_e               xtn_type;
    rand int unsigned           xtn_delay;

    //--------------------------------------------------------------------------
    // Constraints
    //--------------------------------------------------------------------------
    // Bias xtn_type toward normal reads while generating underflow & idle gaps.
    constraint c_xtn_type_dist {
        xtn_type dist {
            RD_GOOD    := 75,
            RD_BAD_UDF := 15,
            RD_IDLE    := 10
        };
    }

    // Assert r_en for GOOD/BAD_UDF transactions and deassert for IDLE cycles.
    constraint c_valid_r_en {
        (xtn_type == RD_IDLE) -> (r_en == 1'b0);
        (xtn_type != RD_IDLE) -> (r_en == 1'b1);
    }

    // Bound pre-read idle delay to exercise zero, short, and long gaps.
    constraint c_delay_range {
        xtn_delay inside {[0:`FIFO_MAX_DELAY]};
        xtn_delay dist {
            0                   := 40,
            [1:2]               := 35,
            [3:`FIFO_MAX_DELAY] := 25
        };
    }

    //--------------------------------------------------------------------------
    // Extern method prototypes
    //--------------------------------------------------------------------------
    extern function new(string name = "fifo_rd_xtn");
    extern function void do_copy(uvm_object rhs);
    extern function bit do_compare(uvm_object rhs, uvm_comparer comparer);
    extern function void do_print(uvm_printer printer);

endclass : fifo_rd_xtn

//----------------- new method -------------------//
function fifo_rd_xtn::new(string name = "fifo_rd_xtn");
    super.new(name);
    r_res     = 1'b1;
    empty     = 1'b1;
    underflow = 1'b0;
    dout      = '0;
    xtn_type  = RD_GOOD;
    xtn_delay = 0;
endfunction : new

//----------------- do_copy method -------------------//
function void fifo_rd_xtn::do_copy(uvm_object rhs);
    fifo_rd_xtn rhs_;
    if (!$cast(rhs_, rhs)) begin
        `uvm_fatal("DO_COPY", "Cast failed: rhs is not of type fifo_rd_xtn")
    end
    super.do_copy(rhs);
    this.r_en      = rhs_.r_en;
    this.r_res     = rhs_.r_res;
    this.empty     = rhs_.empty;
    this.underflow = rhs_.underflow;
    this.dout      = rhs_.dout;
    this.xtn_type  = rhs_.xtn_type;
    this.xtn_delay = rhs_.xtn_delay;
endfunction : do_copy

//----------------- do_compare method -------------------//
function bit fifo_rd_xtn::do_compare(uvm_object rhs, uvm_comparer comparer);
    fifo_rd_xtn rhs_;
    if (!$cast(rhs_, rhs)) begin
        return 1'b0;
    end
    return (super.do_compare(rhs, comparer) &&
            (this.r_res     == rhs_.r_res) &&
            (this.r_en      == rhs_.r_en) &&
            (this.empty     == rhs_.empty) &&
            (this.underflow == rhs_.underflow) &&
            (this.dout      === rhs_.dout));
endfunction : do_compare

//----------------- do_print method -------------------//
function void fifo_rd_xtn::do_print(uvm_printer printer);
    super.do_print(printer);
    // Print every field: knobs, stimulus, and observed state (Part 6.7).
    printer.print_generic("xtn_type", "rd_xtn_e", $bits(xtn_type), xtn_type.name());
    printer.print_field("xtn_delay", xtn_delay, $bits(xtn_delay), UVM_DEC);
    printer.print_field("r_res",     r_res,     1,                UVM_BIN);
    printer.print_field("r_en",      r_en,      1,                UVM_BIN);
    printer.print_field("empty",     empty,     1,                UVM_BIN);
    printer.print_field("underflow", underflow, 1,                UVM_BIN);
    printer.print_field("dout",      dout,      `FIFO_DATA_W,     UVM_HEX);
endfunction : do_print
