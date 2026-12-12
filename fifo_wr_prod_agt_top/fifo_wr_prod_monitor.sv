// =============================================================================
// File    : fifo_wr_prod_monitor.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : Samples write interface pins and broadcasts fifo_wr_xtn items.
// =============================================================================

class fifo_wr_prod_monitor extends uvm_monitor;

    `uvm_component_utils(fifo_wr_prod_monitor)

    //--------------------------------------------------------------------------
    // Handles and analysis port
    //--------------------------------------------------------------------------
    virtual fifo_wr_if.WR_MON_MP    vif;
    fifo_wr_prod_agent_config       m_cfg;
    uvm_analysis_port #(fifo_wr_xtn) monitor_port;

    //--------------------------------------------------------------------------
    // Local state
    //--------------------------------------------------------------------------
    protected bit          in_rst   = 1'b0;
    protected int unsigned gap_cnt  = 0;

    //--------------------------------------------------------------------------
    // Extern method prototypes
    //--------------------------------------------------------------------------
    extern function new(string name = "fifo_wr_prod_monitor", uvm_component parent = null);
    extern function void build_phase(uvm_phase phase);
    extern function void connect_phase(uvm_phase phase);
    extern task run_phase(uvm_phase phase);
    extern task collect_data();
    extern function void report_phase(uvm_phase phase);

endclass : fifo_wr_prod_monitor

//----------------- new method -------------------//
function fifo_wr_prod_monitor::new(string name = "fifo_wr_prod_monitor", uvm_component parent = null);
    super.new(name, parent);
    monitor_port = new("monitor_port", this);
endfunction : new

//----------------- build_phase method -------------------//
function void fifo_wr_prod_monitor::build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(fifo_wr_prod_agent_config)::get(this, "", "fifo_wr_prod_agent_config", m_cfg)) begin
        `uvm_fatal("FIFO_WR_PROD_MONITOR", "cannot get() m_cfg from uvm_config_db. Have you set() it?")
    end
endfunction : build_phase

//----------------- connect_phase method -------------------//
function void fifo_wr_prod_monitor::connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    vif = m_cfg.vif;
endfunction : connect_phase

//----------------- run_phase method -------------------//
task fifo_wr_prod_monitor::run_phase(uvm_phase phase);
    forever begin
        collect_data();
    end
endtask : run_phase

//----------------- collect_data method -------------------//
task fifo_wr_prod_monitor::collect_data();
    fifo_wr_xtn xtn;

    @(vif.mon_cb);
    if (!vif.w_res) begin
        gap_cnt = 0;
        if (!in_rst) begin
            in_rst        = 1'b1;
            xtn           = fifo_wr_xtn::type_id::create("xtn");
            xtn.w_res     = 1'b0;
            xtn.w_en      = 1'b0;
            xtn.din       = '0;
            xtn.full      = vif.mon_cb.full;
            xtn.overflow  = 1'b0;
            xtn.xtn_type  = WR_IDLE;
            xtn.xtn_delay = 0;
            m_cfg.mon_rcvd_xtn_cnt++;
            `uvm_info("FIFO_WR_PROD_MONITOR", $sformatf("printing from monitor\n%s", xtn.sprint()), UVM_LOW)
            monitor_port.write(xtn);
        end
    end else begin
        in_rst = 1'b0;
        if (vif.mon_cb.w_en) begin
            bit                    pre_full;
            bit [`FIFO_DATA_W-1:0] pre_din;
            int unsigned           obs_gap;
            pre_full = vif.mon_cb.full;
            pre_din  = vif.mon_cb.din;
            obs_gap  = gap_cnt;
            gap_cnt  = 0;

            // Sample post_cb (negedge fw_clk) so registered overflow from this edge has settled.
            @(vif.post_cb);
            if (vif.w_res) begin
                xtn           = fifo_wr_xtn::type_id::create("xtn");
                xtn.w_res     = 1'b1;
                xtn.w_en      = 1'b1;
                xtn.din       = pre_din;
                xtn.full      = pre_full;
                xtn.overflow  = vif.post_cb.overflow;
                xtn.xtn_type  = (pre_full) ? WR_BAD_OVF : WR_GOOD;
                xtn.xtn_delay = obs_gap;
                m_cfg.mon_rcvd_xtn_cnt++;
                `uvm_info("FIFO_WR_PROD_MONITOR", $sformatf("printing from monitor\n%s", xtn.sprint()), UVM_LOW)
                monitor_port.write(xtn);
            end else begin
                in_rst        = 1'b1;
                xtn           = fifo_wr_xtn::type_id::create("xtn");
                xtn.w_res     = 1'b0;
                xtn.w_en      = 1'b0;
                xtn.din       = '0;
                xtn.full      = 1'b0;
                xtn.overflow  = 1'b0;
                xtn.xtn_type  = WR_IDLE;
                xtn.xtn_delay = 0;
                m_cfg.mon_rcvd_xtn_cnt++;
                `uvm_info("FIFO_WR_PROD_MONITOR", $sformatf("printing from monitor\n%s", xtn.sprint()), UVM_LOW)
                monitor_port.write(xtn);
            end
        end else begin
            gap_cnt++;
        end
    end
endtask : collect_data

//----------------- report_phase method -------------------//
function void fifo_wr_prod_monitor::report_phase(uvm_phase phase);
    `uvm_info("FIFO_WR_PROD_MONITOR",
              $sformatf("Total write transactions collected: %0d", m_cfg.mon_rcvd_xtn_cnt),
              UVM_LOW)
endfunction : report_phase
