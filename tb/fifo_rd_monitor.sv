//------------------------------------------------------------------------------
// File        : tb/fifo_rd_monitor.sv
// Description : Read-domain passive UVM monitor for async_fifo (fr_clk).
//               Samples r_en, empty, and r_res on posedge fr_clk and tracks a
//               1-cycle pending_read flag so registered dout is captured on the
//               next posedge fr_clk (matching RTL read timing). Also watches
//               async negedge r_res to clear pending_read and notify scoreboard.
//------------------------------------------------------------------------------
`ifndef FIFO_RD_MONITOR_SV
`define FIFO_RD_MONITOR_SV

`ifndef FIFO_DATA_WIDTH
  `define FIFO_DATA_WIDTH 8
`endif

class fifo_rd_monitor extends uvm_monitor;

    `uvm_component_utils(fifo_rd_monitor)

    virtual fifo_rd_if #(`FIFO_DATA_WIDTH) vif;
    uvm_analysis_port #(fifo_rd_seq_item)  rd_ap;

    // Tracks whether the previous fr_clk edge accepted a read (r_en && !empty)
    // so dout can be sampled one fr_clk cycle later when the register updates.
    protected bit pending_read;

    function new(string name = "fifo_rd_monitor", uvm_component parent = null);
        super.new(name, parent);
        rd_ap = new("rd_ap", this);
    endfunction : new

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(virtual fifo_rd_if #(`FIFO_DATA_WIDTH))::get(
                this, "", "rd_vif", vif)) begin
            `uvm_fatal("NO_RD_VIF", "fifo_rd_monitor could not get 'rd_vif' from uvm_config_db")
        end
    endfunction : build_phase

    task run_phase(uvm_phase phase);
        pending_read = 1'b0;

        fork
            // Thread 1: Sample read interface on every rising fr_clk edge.
            forever begin
                fifo_rd_seq_item tr;
                bit              next_pending;

                @(posedge vif.fr_clk);
                tr = fifo_rd_seq_item::type_id::create("rd_tr");
                tr.sample_time = $time;
                tr.empty       = vif.empty;
                tr.underflow   = vif.underflow;
                tr.dout        = vif.dout;

                if (vif.r_res !== 1'b1) begin
                    // Reset clears dout and aborts any in-flight registered read.
                    pending_read       = 1'b0;
                    tr.is_reset        = 1'b1;
                    tr.r_en            = 1'b0;
                    tr.accepted        = 1'b0;
                    tr.attempted_empty = 1'b0;
                end else begin
                    tr.is_reset        = 1'b0;
                    tr.r_en            = (vif.r_en === 1'b1);
                    // If previous cycle accepted a read, dout now holds that payload.
                    tr.accepted        = pending_read;
                    tr.attempted_empty = (vif.r_en === 1'b1) && (vif.empty === 1'b1);

                    // Latch whether THIS cycle kicks off a read for next cycle's dout.
                    next_pending = (vif.r_en === 1'b1) && (vif.empty === 1'b0);
                    pending_read = next_pending;
                end

                rd_ap.write(tr);
            end

            // Thread 2: Clear pending_read immediately on asynchronous negedge r_res
            // so a reset pulse between clocks never leaks stale pending state.
            forever begin
                fifo_rd_seq_item rst_tr;
                @(negedge vif.r_res);
                pending_read = 1'b0;

                rst_tr = fifo_rd_seq_item::type_id::create("rd_rst_tr");
                rst_tr.sample_time     = $time;
                rst_tr.r_en            = 1'b0;
                rst_tr.dout            = vif.dout;
                rst_tr.empty           = vif.empty;
                rst_tr.underflow       = vif.underflow;
                rst_tr.accepted        = 1'b0;
                rst_tr.attempted_empty = 1'b0;
                rst_tr.is_reset        = 1'b1;
                rd_ap.write(rst_tr);
            end
        join
    endtask : run_phase

endclass : fifo_rd_monitor

`endif // FIFO_RD_MONITOR_SV
