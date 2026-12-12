// =============================================================================
// File    : fifo_rd_cons_monitor.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Samples read interface pins and broadcasts fifo_rd_xtn items.
// =============================================================================

class fifo_rd_cons_monitor extends uvm_monitor;

    `uvm_component_utils(fifo_rd_cons_monitor)

    //--------------------------------------------------------------------------
    // Handles and analysis port
    //--------------------------------------------------------------------------
    virtual fifo_rd_if.RD_MON_MP    vif;
    fifo_rd_cons_agent_config       m_cfg;
    uvm_analysis_port #(fifo_rd_xtn) monitor_port;

    //--------------------------------------------------------------------------
    // Local state
    //--------------------------------------------------------------------------
    protected bit          in_rst   = 1'b0;
    protected int unsigned gap_cnt  = 0;

    //--------------------------------------------------------------------------
    // Extern method prototypes
    //--------------------------------------------------------------------------
    extern function new(string name = "fifo_rd_cons_monitor", uvm_component parent = null);
    extern function void build_phase(uvm_phase phase);
    extern function void connect_phase(uvm_phase phase);
    extern task run_phase(uvm_phase phase);
    extern task collect_data();
    extern function void report_phase(uvm_phase phase);

endclass : fifo_rd_cons_monitor

//----------------- new method -------------------//
function fifo_rd_cons_monitor::new(string name = "fifo_rd_cons_monitor", uvm_component parent = null);
    super.new(name, parent);
    monitor_port = new("monitor_port", this);
endfunction : new

//----------------- build_phase method -------------------//
function void fifo_rd_cons_monitor::build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(fifo_rd_cons_agent_config)::get(this, "", "fifo_rd_cons_agent_config", m_cfg)) begin
        `uvm_fatal("FIFO_RD_CONS_MONITOR", "cannot get() m_cfg from uvm_config_db. Have you set() it?")
    end
endfunction : build_phase

//----------------- connect_phase method -------------------//
function void fifo_rd_cons_monitor::connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    vif = m_cfg.vif;
endfunction : connect_phase

//----------------- run_phase method -------------------//
task fifo_rd_cons_monitor::run_phase(uvm_phase phase);
    forever begin
        collect_data();
    end
endtask : run_phase

//----------------- collect_data method -------------------//
task fifo_rd_cons_monitor::collect_data();
    fifo_rd_xtn xtn;

    @(vif.mon_cb);
    if (!vif.r_res) begin
        gap_cnt = 0;
        if (!in_rst) begin
            in_rst        = 1'b1;
            xtn           = fifo_rd_xtn::type_id::create("xtn");
            xtn.r_res     = 1'b0;
            xtn.r_en      = 1'b0;
            xtn.empty     = vif.mon_cb.empty;
            xtn.underflow = 1'b0;
            xtn.dout      = '0;
            xtn.xtn_type  = RD_IDLE;
            xtn.xtn_delay = 0;
            m_cfg.mon_rcvd_xtn_cnt++;
            `uvm_info("FIFO_RD_CONS_MONITOR", $sformatf("printing from monitor\n%s", xtn.sprint()), UVM_LOW)
            monitor_port.write(xtn);
        end
    end else begin
        in_rst = 1'b0;
        if (vif.mon_cb.r_en) begin
            bit          pre_empty;
            int unsigned obs_gap;
            pre_empty = vif.mon_cb.empty;
            obs_gap   = gap_cnt;
            gap_cnt   = 0;

            // Sample post_cb (negedge fr_clk) so 1-cycle registered dout & underflow have settled.
            @(vif.post_cb);
            if (vif.r_res) begin
                xtn           = fifo_rd_xtn::type_id::create("xtn");
                xtn.r_res     = 1'b1;
                xtn.r_en      = 1'b1;
                xtn.empty     = pre_empty;
                xtn.underflow = vif.post_cb.underflow;
                xtn.dout      = vif.post_cb.dout;
                xtn.xtn_type  = (pre_empty) ? RD_BAD_UDF : RD_GOOD;
                xtn.xtn_delay = obs_gap;
                m_cfg.mon_rcvd_xtn_cnt++;
                `uvm_info("FIFO_RD_CONS_MONITOR", $sformatf("printing from monitor\n%s", xtn.sprint()), UVM_LOW)
                monitor_port.write(xtn);
            end else begin
                in_rst        = 1'b1;
                xtn           = fifo_rd_xtn::type_id::create("xtn");
                xtn.r_res     = 1'b0;
                xtn.r_en      = 1'b0;
                xtn.empty     = 1'b1;
                xtn.underflow = 1'b0;
                xtn.dout      = '0;
                xtn.xtn_type  = RD_IDLE;
                xtn.xtn_delay = 0;
                m_cfg.mon_rcvd_xtn_cnt++;
                `uvm_info("FIFO_RD_CONS_MONITOR", $sformatf("printing from monitor\n%s", xtn.sprint()), UVM_LOW)
                monitor_port.write(xtn);
            end
        end else begin
            gap_cnt++;
        end
    end
endtask : collect_data

//----------------- report_phase method -------------------//
function void fifo_rd_cons_monitor::report_phase(uvm_phase phase);
    `uvm_info("FIFO_RD_CONS_MONITOR",
              $sformatf("Total read transactions collected: %0d", m_cfg.mon_rcvd_xtn_cnt),
              UVM_LOW)
endfunction : report_phase
