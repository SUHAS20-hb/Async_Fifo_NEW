//------------------------------------------------------------------------------
// File        : tb/fifo_wr_monitor.sv
// Description : Write-domain passive UVM monitor for async_fifo (fw_clk).
//               Samples w_en, din, full, and w_res in the Active region of
//               posedge fw_clk (matching DUT flip-flop sampling) and also
//               catches async negedge w_res so the scoreboard can flush cleanly.
//               Must NOT drive any DUT pins or decide pass/fail.
//------------------------------------------------------------------------------
`ifndef FIFO_WR_MONITOR_SV
`define FIFO_WR_MONITOR_SV

`ifndef FIFO_DATA_WIDTH
  `define FIFO_DATA_WIDTH 8
`endif

class fifo_wr_monitor extends uvm_monitor;

    `uvm_component_utils(fifo_wr_monitor)

    virtual fifo_wr_if #(`FIFO_DATA_WIDTH) vif;
    uvm_analysis_port #(fifo_wr_seq_item)  wr_ap;

    function new(string name = "fifo_wr_monitor", uvm_component parent = null);
        super.new(name, parent);
        wr_ap = new("wr_ap", this);
    endfunction : new

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(virtual fifo_wr_if #(`FIFO_DATA_WIDTH))::get(
                this, "", "wr_vif", vif)) begin
            `uvm_fatal("NO_WR_VIF", "fifo_wr_monitor could not get 'wr_vif' from uvm_config_db")
        end
    endfunction : build_phase

    task run_phase(uvm_phase phase);
        fork
            // Thread 1: Sample write-side pins on every rising fw_clk edge.
            // Because the driver uses NBA (<=), sampling here in the Active
            // region sees the exact pre-update values captured by the DUT.
            forever begin
                fifo_wr_seq_item tr;
                @(posedge vif.fw_clk);
                tr = fifo_wr_seq_item::type_id::create("wr_tr");
                tr.sample_time = $time;
                tr.w_en        = (vif.w_en === 1'b1);
                tr.din         = vif.din;
                tr.full        = vif.full;
                tr.overflow    = vif.overflow;
                tr.is_reset    = (vif.w_res !== 1'b1);
                // DUT accepts a write only when out of reset and (w_en && !full).
                tr.accepted    = (!tr.is_reset) && (vif.w_en === 1'b1) && (vif.full === 1'b0);
                wr_ap.write(tr);
            end

            // Thread 2: Catch asynchronous active-low reset immediately, even if
            // it pulses between clock edges during mid-operation reset tests.
            forever begin
                fifo_wr_seq_item rst_tr;
                @(negedge vif.w_res);
                rst_tr = fifo_wr_seq_item::type_id::create("wr_rst_tr");
                rst_tr.sample_time = $time;
                rst_tr.w_en        = 1'b0;
                rst_tr.din         = '0;
                rst_tr.full        = vif.full;
                rst_tr.overflow    = vif.overflow;
                rst_tr.accepted    = 1'b0;
                rst_tr.is_reset    = 1'b1;
                wr_ap.write(rst_tr);
            end
        join
    endtask : run_phase

endclass : fifo_wr_monitor

`endif // FIFO_WR_MONITOR_SV
