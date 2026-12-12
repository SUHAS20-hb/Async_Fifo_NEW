// =============================================================================
// File    : fifo_tb.sv
// Project : Async FIFO (UVM Verification)
// Author  : Suhas H
// Date    : 2026-12-12
// Version : 1.0
// Purpose : UVM environment building agent tops, virtual sequencer, scoreboard,
//           coverage, and index-specific configuration DB links.
// =============================================================================

class fifo_tb extends uvm_env;

    `uvm_component_utils(fifo_tb)

    //--------------------------------------------------------------------------
    // Component handles & arrays sized by no_of_duts
    //--------------------------------------------------------------------------
    fifo_wr_prod_agt_top   wr_agt_toph[];
    fifo_rd_cons_agt_top   rd_agt_toph[];
    fifo_virtual_sequencer vseqrh;
    fifo_scoreboard        sbh;
    fifo_coverage          covh;
    fifo_env_config        m_cfg;

    //--------------------------------------------------------------------------
    // Extern method prototypes
    //--------------------------------------------------------------------------
    extern function new(string name = "fifo_tb", uvm_component parent = null);
    extern function void build_phase(uvm_phase phase);
    extern function void connect_phase(uvm_phase phase);

endclass : fifo_tb

//----------------- new method -------------------//
function fifo_tb::new(string name = "fifo_tb", uvm_component parent = null);
    super.new(name, parent);
endfunction : new

//----------------- build_phase method -------------------//
function void fifo_tb::build_phase(uvm_phase phase);
    super.build_phase(phase);
    if (!uvm_config_db#(fifo_env_config)::get(this, "", "fifo_env_config", m_cfg)) begin
        `uvm_fatal("FIFO_TB", "cannot get() m_cfg from uvm_config_db. Have you set() it?")
    end

    if (m_cfg.has_fifo_wr_prod_agent) begin
        wr_agt_toph = new[m_cfg.no_of_duts];
        foreach (wr_agt_toph[i]) begin
            // Use index-specific instance path so multi-DUT instances never collide.
            uvm_config_db#(fifo_wr_prod_agent_config)::set(
                this,
                $sformatf("wr_agt_toph[%0d]*", i),
                "fifo_wr_prod_agent_config",
                m_cfg.m_wr_cfg[i]
            );
            wr_agt_toph[i] = fifo_wr_prod_agt_top::type_id::create(
                $sformatf("wr_agt_toph[%0d]", i), this
            );
        end
    end

    if (m_cfg.has_fifo_rd_cons_agent) begin
        rd_agt_toph = new[m_cfg.no_of_duts];
        foreach (rd_agt_toph[i]) begin
            uvm_config_db#(fifo_rd_cons_agent_config)::set(
                this,
                $sformatf("rd_agt_toph[%0d]*", i),
                "fifo_rd_cons_agent_config",
                m_cfg.m_rd_cfg[i]
            );
            rd_agt_toph[i] = fifo_rd_cons_agt_top::type_id::create(
                $sformatf("rd_agt_toph[%0d]", i), this
            );
        end
    end

    if (m_cfg.has_virtual_sequencer) begin
        vseqrh = fifo_virtual_sequencer::type_id::create("vseqrh", this);
    end
    if (m_cfg.has_scoreboard) begin
        sbh = fifo_scoreboard::type_id::create("sbh", this);
    end
    if (m_cfg.has_functional_coverage) begin
        covh = fifo_coverage::type_id::create("covh", this);
    end
endfunction : build_phase

//----------------- connect_phase method -------------------//
function void fifo_tb::connect_phase(uvm_phase phase);
    super.connect_phase(phase);
    if (m_cfg.has_virtual_sequencer) begin
        if (m_cfg.has_fifo_wr_prod_agent) begin
            foreach (wr_agt_toph[i]) begin
                vseqrh.wr_seqrh[i] = wr_agt_toph[i].agnth.seqrh;
            end
        end
        if (m_cfg.has_fifo_rd_cons_agent) begin
            foreach (rd_agt_toph[i]) begin
                vseqrh.rd_seqrh[i] = rd_agt_toph[i].agnth.seqrh;
            end
        end
    end

    if (m_cfg.has_scoreboard) begin
        if (m_cfg.has_fifo_wr_prod_agent) begin
            foreach (wr_agt_toph[i]) begin
                wr_agt_toph[i].agnth.monh.monitor_port.connect(sbh.fifo_wr_h.analysis_export);
            end
        end
        if (m_cfg.has_fifo_rd_cons_agent) begin
            foreach (rd_agt_toph[i]) begin
                rd_agt_toph[i].agnth.monh.monitor_port.connect(sbh.fifo_rd_h.analysis_export);
            end
        end
    end

    if (m_cfg.has_functional_coverage) begin
        if (m_cfg.has_fifo_wr_prod_agent) begin
            foreach (wr_agt_toph[i]) begin
                wr_agt_toph[i].agnth.monh.monitor_port.connect(covh.wr_imp);
            end
        end
        if (m_cfg.has_fifo_rd_cons_agent) begin
            foreach (rd_agt_toph[i]) begin
                rd_agt_toph[i].agnth.monh.monitor_port.connect(covh.rd_imp);
            end
        end
    end
endfunction : connect_phase
