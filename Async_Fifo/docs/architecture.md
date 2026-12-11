# Async FIFO Testbench Architecture (Phase 2)

**Status:** Phase 2 Complete — **Awaiting Gate 2 Human Review** before Phase 3 (`tb/`, `tests/`, `sim/`).  
**References:** [docs/spec.md](spec.md) | [docs/vplan.md](vplan.md) | **DUT:** [rtl/Async_fifo_rtl.sv](../rtl/Async_fifo_rtl.sv)

---

## Plain-English Overview

Because `async_fifo` has **two independent clock domains** (`fw_clk` for writing and `fr_clk` for reading), the testbench uses **two separate active UVM agents**:

1. **Write Agent (`fw_clk` domain):** Drives write requests (`w_en`, `din`) and watches `full`.
2. **Read Agent (`fr_clk` domain):** Drives read requests (`r_en`) and watches `empty` plus registered `dout`.
3. **Top-Level Clock & Reset (`tb_top`):** Generates `fw_clk`, `fr_clk`, `w_res`, and `r_res` directly in `tb_top` (controlled via simulator `+plusargs` for clock ratios `F-06` and optional stretch mid-op reset `F-10`). Monitors observe `w_res`/`r_res` directly on `fifo_wr_if` and `fifo_rd_if`.
4. **Independent Checking & Coverage:** Both monitors stream transactions into one **Scoreboard** (using an independent SystemVerilog queue, zero RTL code shared) and a **Coverage Collector**, while a bound **SVA module** checks pin and pointer rules directly on every clock edge.

**Why separate interfaces (`fifo_wr_if` and `fifo_rd_if`) instead of one combined modport interface?**  
Giving each clock domain its own SystemVerilog interface keeps `uvm_config_db` wiring clean and avoids virtual-interface modport quirks across free simulators (including Vivado `xsim`).

---

## 2.1 Agent Decision Table

| DUT Interface | Agent Needed? | Active or Passive | Why |
|---|---|---|---|
| **Write interface** (`w_en`, `din`, `full` on `fw_clk`) | **Yes** (`fifo_wr_agent`) | **Active** (sequencer + driver + monitor) | Must actively stimulate normal, burst, full/overflow, and corner-pattern writes while passively observing accepted writes (`w_en && !full`). |
| **Read interface** (`r_en`, `empty`, `dout` on `fr_clk`) | **Yes** (`fifo_rd_agent`) | **Active** (sequencer + driver + monitor) | Must actively drive normal, burst, empty/underflow, and back-to-back reads while passively capturing registered `dout` one `fr_clk` cycle after acceptance. |
| **Clocks & resets** (`fw_clk`, `fr_clk`, `w_res`, `r_res`) | **No UVM agent** | Handled in `tb_top` | Standard UVM practice: clocks and async resets live purely in `tb_top` (using `+W_PERIOD_NS`, `+R_PERIOD_NS`, `+R_PHASE_NS`, and `+MID_RESET_NS` plusargs). Monitors watch `w_res`/`r_res` directly on their domain interfaces. |

---

## 2.2 Testbench Block Diagram

```mermaid
flowchart LR
    TEST["UVM Test<br/>(selects clock config &amp; virtual sequence)"] --> VSQ["Virtual Sequencer<br/>(coordinates WR &amp; RD)"]

    subgraph ENV["fifo_env (uvm_env)"]
        direction LR
        subgraph WRA["fifo_wr_agent (Active, fw_clk)"]
            WSQ["fifo_wr_sequencer"] --> WDR["fifo_wr_driver"]
            WMN["fifo_wr_monitor"]
        end
        subgraph RDA["fifo_rd_agent (Active, fr_clk)"]
            RSQ["fifo_rd_sequencer"] --> RDR["fifo_rd_driver"]
            RMN["fifo_rd_monitor"]
        end
        SB["fifo_scoreboard<br/>(Golden Queue + CDC Occupancy Check)"]
        COV["fifo_coverage<br/>(C-01 .. C-12)"]
    end

    VSQ --> WSQ
    VSQ --> RSQ

    TOP["tb_top<br/>(fw_clk, fr_clk, w_res, r_res via plusargs)"]
    DUT["DUT: async_fifo<br/>(rtl/Async_fifo_rtl.sv)"]
    SVA["fifo_sva<br/>(A-01 .. A-09, bound to async_fifo)"]

    TOP -- "fw_clk, w_res, fr_clk, r_res" --> DUT
    WDR -- "w_en, din (fifo_wr_if)" --> DUT
    DUT -- "w_en, din, full" --> WMN
    RDR -- "r_en (fifo_rd_if)" --> DUT
    DUT -- "r_en, empty, dout" --> RMN

    WMN -- "wr_ap" --> SB
    RMN -- "rd_ap" --> SB
    WMN -- "wr_ap" --> COV
    RMN -- "rd_ap" --> COV
    DUT -. "bound signals" .- SVA
```

---

## 2.3 What Each Component Does

Every class or module lives in **one file** and has one clear responsibility (checks stay in the scoreboard/SVA, never in drivers or monitors).

| Component & Planned File | Base / Type | Job (What It Does) | Must Not |
|---|---|---|---|
| **Write Interface**<br>`tb/fifo_wr_if.sv` | `interface` | Bundles `fw_clk`, `w_res`, `w_en`, `din`, `full`. | Contain sequence or scoreboard logic. |
| **Read Interface**<br>`tb/fifo_rd_if.sv` | `interface` | Bundles `fr_clk`, `r_res`, `r_en`, `empty`, `dout`. | Contain sequence or scoreboard logic. |
| **Write Transaction**<br>`tb/fifo_wr_seq_item.sv` | `uvm_sequence_item` | Holds one write cycle's stimulus/observation: `w_en`, `din`, `idle_cycles`, observed `full`, `accepted`, and pattern tag. | Touch interface pins. |
| **Read Transaction**<br>`tb/fifo_rd_seq_item.sv` | `uvm_sequence_item` | Holds one read cycle's stimulus/observation: `r_en`, `idle_cycles`, observed `empty`, captured `dout`, and `accepted`. | Touch interface pins. |
| **Write / Read Sequencers**<br>`tb/fifo_wr_sequencer.sv`, `tb/fifo_rd_sequencer.sv` | `uvm_sequencer` | Routes write/read transactions from sequences to each driver. | Modify pin timing or check results. |
| **Write Driver**<br>`tb/fifo_wr_driver.sv` | `uvm_driver` | Waits for `w_res == 1`, then drives `w_en` and `din` using non-blocking assignment (`<=`) at `posedge fw_clk`. | Check `full` correctness or compare data. |
| **Read Driver**<br>`tb/fifo_rd_driver.sv` | `uvm_driver` | Waits for `r_res == 1`, then drives `r_en` using `<=` at `posedge fr_clk`. | Sample `dout` for checking or compare data. |
| **Write Monitor**<br>`tb/fifo_wr_monitor.sv` | `uvm_monitor` | Samples `w_en`, `din`, `full`, and `w_res` in the Active region of `posedge fw_clk`; broadcasts item on `wr_ap` whenever `w_res == 1` (plus reset/full-attempt metadata). | Drive any DUT pins or decide pass/fail. |
| **Read Monitor**<br>`tb/fifo_rd_monitor.sv` | `uvm_monitor` | Samples `r_en`, `empty`, `r_res` at `posedge fr_clk`. Tracks a 1-cycle `pending_read` flag so it captures registered `dout` on the **next** `posedge fr_clk` (even if `empty` rises on that next edge), then emits on `rd_ap`. | Drive any DUT pins or decide pass/fail. |
| **Write & Read Agents**<br>`tb/fifo_wr_agent.sv`, `tb/fifo_rd_agent.sv` | `uvm_agent` | Builds and connects each domain's sequencer, driver (when `UVM_ACTIVE`), and monitor using `uvm_config_db`. | Contain cross-domain logic. |
| **SVA Checker (Bound)**<br>`tb/fifo_sva.sv` | `module` (via `bind`) | Implements `A-01`–`A-09` (reset values, X/Z freedom, pointer freeze on `full`/`empty`, `dout` hold, 1-bit Gray steps, modulo step, `0 <= occ <= DEPTH`). Every `assert` has a paired `cover`. | Modify any DUT signal or relax checks. |
| **Scoreboard & Ref Model**<br>`tb/fifo_scoreboard.sv` | `uvm_scoreboard` | Independent golden queue (`logic [DATA_WIDTH-1:0] golden_q[$]`). On accepted write, pushes `din`; on completed read, pops front item and compares against `dout` via `uvm_error` on mismatch. Tracks write/read counts, checks `0 <= occ <= DEPTH`, flushes `golden_q` on simultaneous reset, and checks end-of-test drain/accounting. | Share RTL code or drive DUT pins. |
| **Coverage Collector**<br>`tb/fifo_coverage.sv` | `uvm_subscriber` / component | Implements covergroups `C-01`–`C-12` sampled cleanly on domain events (`fw_clk` for writes, `fr_clk` for reads, plus scoreboard occupancy & clock-ratio regime). | Filter or waive uncovered bins silently. |
| **Virtual Sequencer & Env**<br>`tb/fifo_vsequencer.sv`, `tb/fifo_env.sv` | `uvm_sequencer`, `uvm_env` | `fifo_env` instantiates and wires agents, scoreboard, coverage, and virtual sequencer (`vsqr`). | Hardcode single-test stimulus. |
| **Sequences & Tests**<br>`tests/fifo_vseq_pkg.sv`, `tests/fifo_*_test.sv` | `uvm_sequence`, `uvm_test` | Virtual sequences and directed/random tests mapped 1-to-1 to `vplan.md` §1.7. | Bypass `fifo_base_test` or touch pins directly. |
| **Top Harness**<br>`tb/tb_top.sv` | `module` | Instantiates `async_fifo` DUT, interfaces, clock/reset generators, SVA `bind`, puts virtual interfaces in `uvm_config_db`, and calls `run_test()`. | Contain checking logic. |

---

## 2.4 End-to-End Transaction & Timing Flow

### Concrete Timing Walkthrough (Why This Design Is Race-Free)

1. **Active vs. NBA separation:** Drivers update inputs (`w_en <= ...`, `din <= ...`, `r_en <= ...`) using non-blocking assignment (`<=`) at `posedge` of their clock. On the **following** `posedge`, the DUT and the Monitor both sample the **exact same pre-NBA values** in the simulator's Active region before flip-flops update.
2. **1-cycle registered `dout` capture in `fifo_rd_monitor`:**
   - At `fr_clk` edge $k$: monitor sees `r_res == 1 && r_en == 1 && empty == 0`, records `pending_read = 1`.
   - After edge $k$ (NBA region): DUT latches `dout <= mem[b_rptr[6:0]]` and updates `empty <= empty_val`.
   - At `fr_clk` edge $k+1$: monitor sees `pending_read == 1`, samples `dout`, emits the completed read transaction to `rd_ap`, and simultaneously checks whether another read was accepted on edge $k+1$ (supporting seamless back-to-back reads every cycle!).
   - If `!r_res` occurs, `pending_read` resets to `0` so an aborted cycle never emits stale data.
3. **Why `golden_q` push always beats pop in the Scoreboard:**
   - A written byte cannot be read by the read domain until `g_wptr` crosses 2 `fr_clk` synchronizer flip-flops plus 1 `fr_clk` cycle for `empty` to drop—and `rd_monitor` waits 1 more `fr_clk` cycle for registered `dout`.
   - Therefore, `wr_ap.write()` always executes strictly earlier in simulation time than the corresponding `rd_ap.write()`. Using direct `uvm_analysis_imp_decl(_wr)` and `uvm_analysis_imp_decl(_rd)` methods (zero extra thread delay) keeps push/pop ordering deterministic even when `fw_clk` and `fr_clk` edges align.

```mermaid
sequenceDiagram
    participant VS as Virtual Sequence
    participant WD as fifo_wr_driver
    participant DUT as async_fifo (DUT)
    participant WM as fifo_wr_monitor
    participant SB as fifo_scoreboard
    participant RD as fifo_rd_driver
    participant RM as fifo_rd_monitor

    Note over VS,RM: 1. Write 8'hA5 on fw_clk
    VS->>WD: wr_item (w_en=1, din=8'hA5)
    WD->>DUT: Drive w_en<=1, din<=8'hA5 at posedge fw_clk
    DUT->>DUT: Store mem[waddr]<=8'hA5, advance g_wptr
    WM->>SB: wr_ap: accepted write (8'hA5) -> golden_q.push_back(8'hA5)

    Note over DUT: ~2-3 fr_clk cycles CDC sync -> empty drops to 0

    Note over VS,RM: 2. Read 8'hA5 on fr_clk (1-cycle registered dout)
    VS->>RD: rd_item (r_en=1)
    RD->>DUT: Drive r_en<=1 at posedge fr_clk (cycle k)
    DUT->>DUT: Latch dout<=mem[raddr] at cycle k (NBA)
    RM->>RM: Cycle k sees r_en && !empty -> pending_read=1
    RM->>SB: Cycle k+1 samples dout (8'hA5) -> rd_ap
    SB->>SB: Pop golden_q (8'hA5) == observed dout (8'hA5) -> PASS
```

---

## 2.5 Phase 3 Build Order (One Component at a Time)

Per project rules, Phase 3 will build, explain, and compile **one component per step** in the 9-stage guide order:

1. **Interfaces & Transactions:** `fifo_wr_if.sv`, `fifo_rd_if.sv`, `fifo_wr_seq_item.sv`, `fifo_rd_seq_item.sv`
2. **Write & Read Agents:** sequencers, drivers, monitors, and agent wrappers (`fifo_wr_*`, `fifo_rd_*`)
3. **Bound SVA Module:** `fifo_sva.sv` (`A-01`–`A-09` with paired `cover` properties)
4. **Scoreboard & Reference Model:** `fifo_scoreboard.sv` (golden queue + occupancy/CDC bounds)
5. **Coverage Collector, Virtual Sequencer, Env & Base Test:** `fifo_coverage.sv`, `fifo_vsequencer.sv`, `fifo_env.sv`, `tb_top.sv`, `fifo_base_test.sv`
6. **Smoke Test:** `fifo_smoke_rw_test` (`F-02` — first green simulation milestone)
7. **Directed & Fault/Stress Tests:** `fifo_reset_test`, `fifo_full_overflow_test`, `fifo_empty_underflow_test`, `fifo_wraparound_test`, `fifo_data_patterns_test`
8. **Async Clock & Random Stress Closure:** `fifo_async_clocks_test`, `fifo_random_stress_test` (`100%` minimum-scope functional coverage)
9. **Stretch Tests (if enabled):** `fifo_param_sweep_test` (`F-09`), `fifo_mid_reset_test` (`F-10`)
