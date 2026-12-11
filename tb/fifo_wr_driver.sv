//------------------------------------------------------------------------------
// File        : tb/fifo_wr_driver.sv
// Description : Write-domain UVM driver for async_fifo (fw_clk domain).
//               Converts fifo_wr_seq_item into pin activity on fifo_wr_if.
//               Must NOT inspect full for pass/fail or compare data.
//------------------------------------------------------------------------------
`ifndef FIFO_WR_DRIVER_SV
`define FIFO_WR_DRIVER_SV

`ifndef FIFO_DATA_WIDTH
  `define FIFO_DATA_WIDTH 8
`endif

class fifo_wr_driver extends uvm_driver #(fifo_wr_seq_item);

    `uvm_component_utils(fifo_wr_driver)

    virtual fifo_wr_if #(`FIFO_DATA_WIDTH) vif;

    function new(string name = "fifo_wr_driver", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(virtual fifo_wr_if #(`FIFO_DATA_WIDTH))::get(
                this, "", "wr_vif", vif)) begin
            `uvm_fatal("NO_WR_VIF", "fifo_wr_driver could not get 'wr_vif' from uvm_config_db")
        end
    endfunction : build_phase

    task run_phase(uvm_phase phase);
        fifo_wr_seq_item req;
        bit              was_idle;

        // Keep write inputs cleanly deasserted at t=0 and during initial reset.
        vif.w_en <= 1'b0;
        vif.din  <= '0;
        was_idle  = 1'b1;

        wait (vif.w_res === 1'b1);
        @(posedge vif.fw_clk);

        forever begin
            seq_item_port.get_next_item(req);

            // If arriving from an idle wait, align to a clean fw_clk edge
            // before putting the next transaction onto the bus.
            if (was_idle) begin
                @(posedge vif.fw_clk);
            end

            // Hold pins idle while write reset is active (startup or mid-op reset).
            while (vif.w_res !== 1'b1) begin
                vif.w_en <= 1'b0;
                vif.din  <= '0;
                @(posedge vif.fw_clk);
            end

            // Insert requested idle cycles between transfers when idle_cycles > 0.
            if (req.idle_cycles > 0) begin
                vif.w_en <= 1'b0;
                vif.din  <= '0;
                repeat (req.idle_cycles) begin
                    @(posedge vif.fw_clk);
                    while (vif.w_res !== 1'b1) @(posedge vif.fw_clk);
                end
            end

            // Drive item with non-blocking assignments so DUT and monitor sample
            // these values cleanly on the next posedge fw_clk (Active region).
            vif.w_en <= req.w_en;
            vif.din  <= req.din;

            // Wait for that sampling clock edge before releasing item_done(),
            // guaranteeing even a 1-item sequence cannot finish before DUT samples it.
            @(posedge vif.fw_clk);
            seq_item_port.item_done();

            // Wait through this edge's NBA region so back-to-back sequence loops
            // can queue the next item without inserting an unwanted idle bubble.
            uvm_wait_for_nba_region();
            if (!seq_item_port.has_do_available()) begin
                vif.w_en <= 1'b0;
                vif.din  <= '0;
                was_idle  = 1'b1;
            end else begin
                was_idle  = 1'b0;
            end
        end
    endtask : run_phase

endclass : fifo_wr_driver

`endif // FIFO_WR_DRIVER_SV
