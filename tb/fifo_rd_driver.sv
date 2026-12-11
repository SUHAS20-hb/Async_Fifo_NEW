//------------------------------------------------------------------------------
// File        : tb/fifo_rd_driver.sv
// Description : Read-domain UVM driver for async_fifo (fr_clk domain).
//               Converts fifo_rd_seq_item into r_en pin activity on fifo_rd_if.
//               Must NOT inspect dout/empty for pass/fail checking.
//------------------------------------------------------------------------------
`ifndef FIFO_RD_DRIVER_SV
`define FIFO_RD_DRIVER_SV

`ifndef FIFO_DATA_WIDTH
  `define FIFO_DATA_WIDTH 8
`endif

class fifo_rd_driver extends uvm_driver #(fifo_rd_seq_item);

    `uvm_component_utils(fifo_rd_driver)

    virtual fifo_rd_if #(`FIFO_DATA_WIDTH) vif;

    function new(string name = "fifo_rd_driver", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(virtual fifo_rd_if #(`FIFO_DATA_WIDTH))::get(
                this, "", "rd_vif", vif)) begin
            `uvm_fatal("NO_RD_VIF", "fifo_rd_driver could not get 'rd_vif' from uvm_config_db")
        end
    endfunction : build_phase

    task run_phase(uvm_phase phase);
        fifo_rd_seq_item req;
        bit              was_idle;

        // Keep r_en cleanly deasserted at t=0 and during initial reset.
        vif.r_en <= 1'b0;
        was_idle  = 1'b1;

        wait (vif.r_res === 1'b1);
        @(posedge vif.fr_clk);

        forever begin
            seq_item_port.get_next_item(req);

            // Align to a clean fr_clk edge when waking up from an idle gap.
            if (was_idle) begin
                @(posedge vif.fr_clk);
            end

            // Hold r_en low while read reset is active (startup or mid-op reset).
            while (vif.r_res !== 1'b1) begin
                vif.r_en <= 1'b0;
                @(posedge vif.fr_clk);
            end

            // Insert requested idle cycles between read transfers.
            if (req.idle_cycles > 0) begin
                vif.r_en <= 1'b0;
                repeat (req.idle_cycles) begin
                    @(posedge vif.fr_clk);
                    while (vif.r_res !== 1'b1) @(posedge vif.fr_clk);
                end
            end

            // Drive r_en via NBA so DUT and monitor sample it at next posedge fr_clk.
            vif.r_en <= req.r_en;

            // Wait for that sampling edge before item_done() so even a 1-read
            // sequence cannot end before the DUT latches the read request.
            @(posedge vif.fr_clk);
            seq_item_port.item_done();

            // Wait through this edge's NBA region so back-to-back read bursts
            // can queue the next item with zero idle bubbles.
            uvm_wait_for_nba_region();
            if (!seq_item_port.has_do_available()) begin
                vif.r_en <= 1'b0;
                was_idle  = 1'b1;
            end else begin
                was_idle  = 1'b0;
            end
        end
    endtask : run_phase

endclass : fifo_rd_driver

`endif // FIFO_RD_DRIVER_SV
