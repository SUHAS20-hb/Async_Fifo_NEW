//------------------------------------------------------------------------------
// File        : tb/fifo_env.sv
// Description : Top-level UVM verification environment instantiating and wiring
//               wr_agent, rd_agent, scoreboard, coverage collector, and vsqr.
//------------------------------------------------------------------------------
`ifndef FIFO_ENV_SV
`define FIFO_ENV_SV

class fifo_env extends uvm_env;

    `uvm_component_utils(fifo_env)

    fifo_wr_agent   wr_agent;
    fifo_rd_agent   rd_agent;
    fifo_scoreboard sb;
    fifo_coverage   cov;
    fifo_vsequencer vsqr;

    function new(string name = "fifo_env", uvm_component parent = null);
        super.new(name, parent);
    endfunction : new

    function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        wr_agent = fifo_wr_agent::type_id::create("wr_agent", this);
        rd_agent = fifo_rd_agent::type_id::create("rd_agent", this);
        sb       = fifo_scoreboard::type_id::create("sb", this);
        cov      = fifo_coverage::type_id::create("cov", this);
        vsqr     = fifo_vsequencer::type_id::create("vsqr", this);
    endfunction : build_phase

    function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);

        // Connect monitors to scoreboard and functional coverage.
        wr_agent.wr_ap.connect(sb.wr_imp);
        rd_agent.rd_ap.connect(sb.rd_imp);
        wr_agent.wr_ap.connect(cov.wr_imp);
        rd_agent.rd_ap.connect(cov.rd_imp);

        // Share scoreboard handle so coverage reads exact golden occupancy.
        cov.sb = sb;

        // Hook active sub-sequencers onto the virtual sequencer.
        if (wr_agent.get_is_active() == UVM_ACTIVE) begin
            vsqr.wr_sqr = wr_agent.sqr;
        end
        if (rd_agent.get_is_active() == UVM_ACTIVE) begin
            vsqr.rd_sqr = rd_agent.sqr;
        end
    endfunction : connect_phase

endclass : fifo_env

`endif // FIFO_ENV_SV
