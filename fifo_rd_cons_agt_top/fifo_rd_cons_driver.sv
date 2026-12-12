// =============================================================================
// File    : fifo_rd_cons_driver.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Drives read requests onto fifo_rd_if and logs items via sprint().
// =============================================================================

class fifo_rd_cons_driver extends uvm_driver #(fifo_rd_xtn);

    `uvm_component_utils(fifo_rd_cons_driver)

    //--------------------------------------------------------------------------
    // Handles
    //--------------------------------------------------------------------------
    virtual fifo_rd_if.RD_DRV_MP vif;
    fifo_rd_cons_agent_config    m_cfg;

    //--------------------------------------------------------------------------
    // Extern method prototypes
    //--------------------------------------------------------------------------
    extern function new(string name = "fifo_rd_cons_driver", uvm_component parent = null);
    extern function void build_phase(uvm_phase phase);
    extern function void connect_phase(uvm_phase phase);
    extern task run_phase(uvm_phase phase);
    extern task send_to_dut(fifo_rd_xtn xtn);
    extern function void report_phase(uvm_phase phase);

endclass : fifo_rd_cons_driver

//----------------- new method -------------------//
function fifo_rd_cons_driver::new(string name = "fifo_rd_cons_driver", uvm_component parent = null);
    super.new(name, parent);
endfunction : new

//----------------- build_phase method -------------------//
function void fifo_rd_cons_driver::build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(fifo_rd_cons_agent_config)::get(this, "", "fifo_rd_cons_agent_config", m_cfg)) begin
        `uvm_fatal("FIFO_RD_CONS_DRIVER", "cannot get() m_cfg from uvm_config_db. Have you set() it?")
    end
endfunction : build_phase

//----------------- connect_phase method -------------------//
function void fifo_rd_cons_driver::connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    vif = m_cfg.vif;
endfunction : connect_phase

//----------------- run_phase method -------------------//
task fifo_rd_cons_driver::run_phase(uvm_phase phase);
    bit was_idle;
    @(vif.drv_cb);
    vif.drv_cb.r_en <= 1'b0;
    was_idle = 1'b1;

    forever begin
        if (was_idle) begin
            seq_item_port.get_next_item(req);
            @(vif.drv_cb);
        end
        send_to_dut(req);
        seq_item_port.item_done();

        // Pull next item immediately when queued so back-to-back reads have zero idle bubbles.
        seq_item_port.try_next_item(req);
        if (req == null) begin
            vif.drv_cb.r_en <= 1'b0;
            was_idle = 1'b1;
        end else begin
            was_idle = 1'b0;
        end
    end
endtask : run_phase

//----------------- send_to_dut method -------------------//
task fifo_rd_cons_driver::send_to_dut(fifo_rd_xtn xtn);
    `uvm_info("FIFO_RD_CONS_DRIVER", $sformatf("printing from driver\n%s", xtn.sprint()), UVM_LOW)

    while (!vif.r_res) begin
        vif.drv_cb.r_en <= 1'b0;
        @(vif.drv_cb);
    end

    // Honor pre-transaction delay knob.
    repeat (xtn.xtn_delay) begin
        vif.drv_cb.r_en <= 1'b0;
        @(vif.drv_cb);
        while (!vif.r_res) begin
            @(vif.drv_cb);
        end
    end

    // Normal reads wait while FIFO is empty; fault (RD_BAD_UDF) forces r_en=1 anyway.
    if (xtn.xtn_type == RD_GOOD) begin
        while (vif.r_res && vif.drv_cb.empty) begin
            vif.drv_cb.r_en <= 1'b0;
            @(vif.drv_cb);
        end
    end

    if (!vif.r_res) begin
        vif.drv_cb.r_en <= 1'b0;
        return;
    end

    vif.drv_cb.r_en <= xtn.r_en;
    @(vif.drv_cb);
    m_cfg.drv_data_sent_cnt++;
endtask : send_to_dut

//----------------- report_phase method -------------------//
function void fifo_rd_cons_driver::report_phase(uvm_phase phase);
    `uvm_info("FIFO_RD_CONS_DRIVER",
              $sformatf("Total read requests driven: %0d", m_cfg.drv_data_sent_cnt),
              UVM_LOW)
endfunction : report_phase
