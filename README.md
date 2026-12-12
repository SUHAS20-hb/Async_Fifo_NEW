# Dual-Clock Asynchronous FIFO — Design & UVM Verification

**Status:** `VERIFY` mode (`rtl/` frozen at `rtl-freeze-v1`, `[commit 20dc06d]`), **Phase `P3` Complete (Compiled Locally)** — awaiting VCS/Questa runtime smoke test (`Gate G3`) and regression (`Gate G4`).  
*(Honesty notice: D5 RTL sanity simulation passed locally in ModelSim; runtime UVM simulation, assertions, coverage merge, and mutation checks are **Not done** until run on VCS or licensed QuestaSim.)*

---

## 1. Overview
`async_fifo` is a parameterized dual-clock asynchronous FIFO (`DATA_WIDTH=8`, `ADDR_WIDTH=7`, `DEPTH=128`) moving data safely across independent write (`fw_clk`) and read (`fr_clk`) clock domains using Gray-coded pointers, 2-flip-flop CDC synchronizers, registered `dout` output, `full`/`empty` backpressure, and 1-cycle registered `overflow`/`underflow` error pulses (`[docs/spec.md]` §1, `[docs/arch_spec.md]` §1).

---

## 2. Scope
| Scope | Items | Status | Source |
|---|---|---|---|
| **Minimum (`F-01`..`F-08`)** | Async reset init, basic/back-to-back R/W + `dout` hold, `full`/`overflow`, `empty`/`underflow`, simultaneous R/W, pointer wrap (`>256`), async clock ratios, corner data patterns | RTL `D5` sanity **PASS**; UVM tests **Compiled** / runtime **Not done** (`Gate G3`/`G4`) | `[docs/status.md]`, `[docs/vplan.md]` §1.1 |
| **Stretch (`F-09`..`F-10`)** | Parameterized builds (`DATA_WIDTH=16`/`32`, `ADDR_WIDTH=4`), simultaneous mid-operation reset recovery | UVM tests coded (`fifo_param_sweep_test`, `fifo_mid_reset_test`); runtime **Not done** | `[docs/spec.md]` §1, `[docs/vplan.md]` §1.1 |
| **Out of Scope** | Non-power-of-2 depth, `ADDR_WIDTH < 2`, combinational FWFT `dout`, programmable thresholds, single-domain mid-run reset | Explicitly excluded | `[docs/arch_spec.md]` §2.2 |

---

## 3. Documentation Flow

```mermaid
flowchart LR
    D1["D1: docs/arch_spec.md (Approve D1)"] --> D2["D2: docs/uarch_spec.md (APPROVE D2)"]
    D2 --> D34["D3-D4: rtl/*.v Verilog-2001"]
    D34 --> D56["D5-D6: sim_design sanity + docs/signoff_report.md"]
    D56 --> FZ["/freeze-rtl (approve FZ, rtl-freeze-v1)"]
    FZ --> P1["P1: docs/vplan.md + docs/waves (Approve G1)"]
    P1 --> P2["P2: docs/architecture.md (Approve g2)"]
    P2 --> P3["P3: UVM TB + SVA (Gate G3 - Pending VCS/Questa run)"]
    P3 --> P4["P4: docs/signoff.md (Gate G4 - Not done)"]
```

---

## 4. Design Description (`rtl-freeze-v1`, `[commit 20dc06d]`)

### 4.1 Context Diagram (Black Box)
```mermaid
flowchart LR
    CLK["Clock & Reset Source"]
    WP["Write Producer Agent"]
    DUT["async_fifo (black box)"]
    RC["Read Consumer Agent"]
    CLK -- "fw_clk (1), w_res (1)" --> DUT
    CLK -- "fr_clk (1), r_res (1)" --> DUT
    WP -- "w_en (1), din [DATA_WIDTH-1:0]" --> DUT
    DUT -- "full (1), overflow (1)" --> WP
    RC -- "r_en (1)" --> DUT
    DUT -- "empty (1), underflow (1), dout [DATA_WIDTH-1:0]" --> RC
```

### 4.2 Sub-Module Diagram
```mermaid
flowchart LR
    EXT_W["Write Producer + Clocks (fw_clk, w_res)"]
    EXT_R["Read Consumer + Clocks (fr_clk, r_res)"]
    subgraph TOP_WRAP["async_fifo.v (structural top)"]
        subgraph WR_BOX["fw_clk domain"]
            WPH["w_ptr_handler.v (fw_clk)"]
            RSYNC["cdc_sync.v : u_sync_r2w (fw_clk)"]
        end
        subgraph MEM_BOX["Dual-clock RAM (fw_clk write / fr_clk read)"]
            MEM["fifo_mem.v (fw_clk wr, fr_clk rd)"]
        end
        subgraph RD_BOX["fr_clk domain"]
            WSYNC["cdc_sync.v : u_sync_w2r (fr_clk)"]
            RPH["r_ptr_handler.v (fr_clk)"]
        end
    end
    EXT_W -- "w_en (1)" --> WPH
    EXT_W -- "din (DATA_WIDTH)" --> MEM
    WPH -- "full (1), overflow (1)" --> EXT_W
    WPH -- "w_fire (1), w_addr (ADDR_WIDTH)" --> MEM
    WPH -- "g_wptr (PTR_WIDTH)" --> WSYNC
    WSYNC -- "sync_g_wptr (PTR_WIDTH)" --> RPH
    RPH -- "r_fire (1), r_addr (ADDR_WIDTH)" --> MEM
    RPH -- "g_rptr (PTR_WIDTH)" --> RSYNC
    RSYNC -- "sync_g_rptr (PTR_WIDTH)" --> WPH
    EXT_R -- "r_en (1)" --> RPH
    RPH -- "empty (1), underflow (1)" --> EXT_R
    MEM -- "dout (DATA_WIDTH)" --> EXT_R
```

### 4.3 Pipeline / Datapath Diagram & Latency Summary
```mermaid
flowchart LR
    subgraph FW_DOM["fw_clk domain (async active-low w_res)"]
        W_IN["Inputs: w_en, din"] -- "0 cycles" --> C_WFIRE["comb: w_fire = w_en & ~full_q, ovf_next = w_en & full_q"]
        C_WFIRE -- "0 cycles" --> FF_OVF[["FF: overflow_q (w_ptr_handler.v)"]]
        FF_OVF -- "+1 cycle" --> PIN_OVF["Output: overflow"]
        C_WFIRE -- "0 cycles" --> FF_MEM[["FF: mem_q array (fifo_mem.v)"]]
        W_IN -- "0 cycles" --> FF_MEM
        C_WFIRE -- "0 cycles" --> C_WPTR["comb: b_wptr_next, g_wptr_next"]
        C_WPTR -- "0 cycles" --> FF_WPTR[["FF: b_wptr_q, g_wptr_q (w_ptr_handler.v)"]]
        FF_WPTR -- "+1 cycle" --> C_WPTR
        FF_WPTR -- "+1 cycle" --> FF_MEM
        C_WPTR -- "0 cycles" --> C_FULL["comb: full_next Gray MSB-2-inv compare"]
        FF_R2W_S1[["FF: sync_s1_q (cdc_sync.v u_sync_r2w)"]] -- "+1 cycle" --> FF_R2W_S2[["FF: sync_s2_q (cdc_sync.v u_sync_r2w)"]]
        FF_R2W_S2 -- "+1 cycle" --> C_FULL
        C_FULL -- "0 cycles" --> FF_FULL[["FF: full_q (w_ptr_handler.v)"]]
        FF_FULL -- "+1 cycle" --> PIN_FULL["Output: full"]
        FF_FULL -- "+1 cycle" --> C_WFIRE
    end
    subgraph FR_DOM["fr_clk domain (async active-low r_res)"]
        FF_WPTR -- "+1 cycle (CDC async)" --> FF_W2R_S1[["FF: sync_s1_q (cdc_sync.v u_sync_w2r)"]]
        FF_W2R_S1 -- "+1 cycle" --> FF_W2R_S2[["FF: sync_s2_q (cdc_sync.v u_sync_w2r)"]]
        FF_W2R_S2 -- "+1 cycle" --> C_EMPTY
        R_IN["Input: r_en"] -- "0 cycles" --> C_RFIRE["comb: r_fire = r_en & ~empty_q, udf_next = r_en & empty_q"]
        C_RFIRE -- "0 cycles" --> FF_UDF[["FF: underflow_q (r_ptr_handler.v)"]]
        FF_UDF -- "+1 cycle" --> PIN_UDF["Output: underflow"]
        C_RFIRE -- "0 cycles" --> FF_DOUT[["FF: dout_q (fifo_mem.v)"]]
        FF_MEM -- "+1 cycle (written prior to CDC release)" --> C_RMUX["comb: RAM read mux mem_q[r_addr]"]
        C_RMUX -- "0 cycles" --> FF_DOUT
        FF_DOUT -- "+1 cycle" --> PIN_DOUT["Output: dout"]
        C_RFIRE -- "0 cycles" --> C_RPTR["comb: b_rptr_next, g_rptr_next"]
        C_RPTR -- "0 cycles" --> FF_RPTR[["FF: b_rptr_q, g_rptr_q (r_ptr_handler.v)"]]
        FF_RPTR -- "+1 cycle" --> C_RPTR
        FF_RPTR -- "+1 cycle" --> C_RMUX
        FF_RPTR -- "+1 cycle (CDC async)" --> FF_R2W_S1
        C_RPTR -- "0 cycles" --> C_EMPTY["comb: empty_next Gray equality compare"]
        C_EMPTY -- "0 cycles" --> FF_EMPTY[["FF: empty_q (r_ptr_handler.v)"]]
        FF_EMPTY -- "+1 cycle" --> PIN_EMPTY["Output: empty"]
        FF_EMPTY -- "+1 cycle" --> C_RFIRE
    end
```

- **Key latencies (`[docs/uarch_spec.md]` §1.4):** Write store / `full` / `overflow` = `1 fw_clk`; accepted `dout` / `empty` / `underflow` = `1 fr_clk`; CDC flag release = `1 source + 3 dest cycles (+ 0..1 phase skew)`.
- **Sub-blocks (`rtl/`):** `async_fifo.v` (structural wrapper), `w_ptr_handler.v`, `r_ptr_handler.v`, `cdc_sync.v` (2-FF CDC synchronizer `[1]`), `fifo_mem.v` (`128x8` array + registered `dout`), `async_fifo_defs.vh`.
- **Register map:** No CSR register bus; internal architectural state reset values (`mem_q=0`, `empty_q=1`, all other flags/pointers `=0`) are fixed in `[docs/uarch_spec.md]` §5.

---

## 5. Test Architecture (`[docs/architecture.md]`)

| Interface / Agent | File Paths | Role |
|---|---|---|
| `fifo_wr_if` -> `fifo_wr_prod` (Active) | `tb/fifo_wr_if.sv`, `fifo_wr_prod_agt_top/*.sv` | Drives `w_en`, `din`; monitors `full`, `overflow` |
| `fifo_rd_if` -> `fifo_rd_cons` (Active) | `tb/fifo_rd_if.sv`, `fifo_rd_cons_agt_top/*.sv` | Drives `r_en`; monitors `empty`, `underflow`, `dout` |
| Environment & Checkers | `tb/fifo_tb.sv`, `tb/fifo_scoreboard.sv`, `tb/fifo_coverage.sv`, `tb/fifo_sva.sv`, `tb/top.sv` | Dual-stream `exp_q` scoreboard, SVA (`A-01..A-12`), covergroups (`C-01..C-10`) |
| Test Package & Library | `test/fifo_test_pkg.sv`, `test/fifo_vtest_lib.sv` | Part 6.9 package order + 10 UVM tests (`fifo_*_test`) |

```mermaid
flowchart LR
    TEST["fifo_*_test"] --> VSQ["fifo_virtual_sequencer"]
    subgraph ENV["fifo_tb"]
        VSQ --> WSQR["fifo_wr_prod_sequencer"] --> WDRV["fifo_wr_prod_driver"]
        VSQ --> RSQR["fifo_rd_cons_sequencer"] --> RDRV["fifo_rd_cons_driver"]
        WMON["fifo_wr_prod_monitor"] --> SB["fifo_scoreboard"]
        RMON["fifo_rd_cons_monitor"] --> SB
        WMON --> COV["fifo_coverage"]
        RMON --> COV
    end
    DUT["async_fifo (rtl-freeze-v1) + fifo_sva bind"]
    WDRV -- "w_en, din" --> DUT
    DUT -- "full, overflow" --> WMON
    RDRV -- "r_en" --> DUT
    DUT -- "empty, underflow, dout" --> RMON
```

---

## 6. Verification Plan Summary (`[docs/vplan.md]` §1.7)

| ID | Feature | Wave | Coverpoints | Assertions | Checker | Test | Status |
|---|---|---|---|---|---|---|---|
| `F-01` | Reset init & release | `W-01` | `C-01` | `A-01..A-03` | `fifo_scoreboard` + SVA | `fifo_reset_test` | `Not done` (compiled) |
| `F-02` | Basic R/W & `dout` hold | `W-02` | `C-02,C-04,C-07,C-08` | `A-03,A-08,A-09` | `fifo_scoreboard` | `fifo_smoke_rw_test` | `Not done` (compiled) |
| `F-03` | Full & `overflow` pulse | `W-03` | `C-02,C-03` | `A-04,A-05,A-09` | `fifo_scoreboard` + SVA | `fifo_full_overflow_test` | `Not done` (compiled) |
| `F-04` | Empty & `underflow` pulse | `W-04` | `C-04,C-05` | `A-06,A-07,A-08` | `fifo_scoreboard` + SVA | `fifo_empty_underflow_test` | `Not done` (compiled) |
| `F-05` | Simultaneous R/W | `W-05` | `C-06,C-08` | `A-10` | `fifo_scoreboard` + SVA | `fifo_sim_rw_test` | `Not done` (compiled) |
| `F-06` | Pointer wrap-around | `W-06` | `C-06,C-07` | `A-11` | `fifo_scoreboard` + SVA | `fifo_wraparound_test` | `Not done` (compiled) |
| `F-07` | Async clocks & CDC lag | `W-07` | `C-09` | `A-11,A-12` | `fifo_scoreboard` + SVA | `fifo_async_clocks_test` | `Not done` (compiled) |
| `F-08` | Corner data & random | `W-06` | `C-07,C-08` | `A-03` | `fifo_scoreboard` | `fifo_rand_stress_test` | `Not done` (compiled) |
| `F-09` | Param geometry *(stretch)* | `W-03` | `C-10` | `A-01..A-11` | `fifo_scoreboard` | `fifo_param_sweep_test` | `Not done` (compiled) |
| `F-10` | Mid-op reset *(stretch)* | `W-08` | `C-01,C-10` | `A-01,A-02` | `fifo_scoreboard` | `fifo_mid_reset_test` | `Not done` (compiled) |

---

## 7. Design Details
- **Depth sizing (`[docs/arch_spec.md]` §3.3):** $D_{\min} = B - \lfloor B \cdot \frac{f_r d_r}{f_w d_w} \rfloor$ ($128$ covers $B=160$ at $100\text{ MHz}/28.57\text{ MHz}$).
- **MTBF (`[docs/arch_spec.md]` §3.4):** $\text{MTBF} = \frac{e^{t_{\text{res}}/\tau}}{T_0 f_{\text{clk}} f_{\text{data}}}$ with $t_{\text{res}} = (N-1)T_{\text{clk}} - t_{\text{su}}$, $N=2$ stages in `[rtl/cdc_sync.v]`.
- **Gray comparison (`[rtl/w_ptr_handler.v]`, `[rtl/r_ptr_handler.v]`):** Empty matches exact Gray equality; full compares top two bits inverted (`{~sync_g_rptr[MSB:MSB-1], ...}`) `[1]`.
- **Race-free monitor split (`[fifo_wr_prod_agt_top/fifo_wr_prod_monitor.sv]`, `[fifo_rd_cons_agt_top/fifo_rd_cons_monitor.sv]`):** Captures request/backpressure on `@(posedge)` (`mon_cb`) and 1-cycle registered `overflow`/`underflow`/`dout` on `@(negedge)` (`post_cb`).

---

## 8. How to Run (`[sim/Makefile]`)
- **Prerequisites:** Synopsys VCS + Verdi (`VERDI_HOME`) or licensed Mentor QuestaSim for full UVM + SVA + coverage; ModelSim 20.1 ASE runs Verilog-2001 D5 sanity and UVM compile checks locally.
- **VCS Smoke & Regression Commands (from `sim/`):**
  ```bash
  make sv_cmp SIMULATOR=VCS
  make run_smoke SIMULATOR=VCS     # logs/smoke.log, waves/smoke.fsdb
  make regress SIMULATOR=VCS       # full minimum suite + urgReport
  ```
- **QuestaSim Commands (from `sim/`):**
  ```bash
  make regress SIMULATOR=Questa    # logs/test*.log, covhtmlreport/
  ```
- **D5 Sanity Run (from `sim_design/`):** Compile `../rtl/*.v` and `tb_sanity_async_fifo.v`, then run `work.tb_sanity_async_fifo`.

---

## 9. Results

### Observed Design Verification Logs (Verified on Disk)
| Check / Test | Simulator | Result / Counts | Log Source |
|---|---|---|---|
| D6 Standalone RTL Lint | ModelSim 2020.1 `-vlog01compat -lint` | **PASS** (`0` errors, `0` warnings) | `[sim_design/logs/rtl_lint.log]` |
| D5 Sanity Testbench (`CC-01..CC-07`) | ModelSim 2020.1 `vsim` | **PASS** (`WR_OK=559`, `RD_OK=559`, `OVF=4`, `UDF=1`, `ERRORS=0`) | `[sim_design/logs/tb_sanity_async_fifo.log]` |
| P3 Full UVM TB Compile | ModelSim 2020.1 `vlog -sv +define+UVM_NO_DPI` | **Compiled (`Errors: 0`)** (`vsim` runtime gated by ASE license) | Interactive tool output |

### UVM Regression, Assertions, and Coverage (`G3`/`G4`)
- `fifo_smoke_rw_test` (`G3` runtime log, driver/monitor `sprint()` verification): **Not done**
- Minimum regression suite (`fifo_reset_test`, `fifo_full_overflow_test`, `fifo_empty_underflow_test`, `fifo_sim_rw_test`, `fifo_wraparound_test`, `fifo_async_clocks_test`, `fifo_rand_stress_test`): **Not done**
- Functional coverage (`C-01..C-09`) & SVA paired `cover` closure (`A-01..A-12`): **Not done**

---

## 10. Sign-Off Status
- **RTL Design Sign-Off (`D6`):** **PASS** (waivers `W-01`..`W-03` documented in `[docs/signoff_report.md]`).
- **Verification Sign-Off (`P4`, `docs/signoff.md`):** **Not done** (awaiting `Gate G3` smoke test and `Gate G4` coverage/mutation evidence).

---

## 11. Mutation Testing
- **Not done** — human-injected RTL copy mutation testing scheduled after `Gate G3` and regression closure (`P4`).

---

## 12. Known Issues & Open Items (`Not done`)
- **Local runtime tool limit:** ModelSim Intel FPGA Starter Edition 20.1 lacks runtime licenses for `randomize()`, SVA concurrent assertions, and covergroups (`vsim-1`), so UVM runtime must execute on VCS/Questa.
- **Not done (`Gate G3`):** Run `make run_smoke`, inspect `sim/logs/smoke.log` for topology & `sprint()` logs, and confirm `APPROVE G3`.
- **Not done (`Gate G4`):** Multi-seed `make regress`, 100% minimum functional coverage + paired SVA cover closure, code coverage review, mutation testing, `docs/signoff.md`, and `APPROVE G4`.

---

## 13. Contribution Log
| Scope | Method / Ownership | Reference |
|---|---|---|
| `rtl/*.v`, `rtl/async_fifo_defs.vh` | Agent-assisted Verilog-2001 refactor from `2df04cb` under human gate approvals (`Approve D1`, `APPROVE D2`, `approve FZ`) | `[commit 20dc06d]` (`rtl-freeze-v1`) |
| `sim_design/tb_sanity_async_fifo.v` | Agent-written self-checking Verilog-2001 bring-up TB, reviewed after fixing drain-loop & scenario-5 wait logic | `[sim_design/logs/tb_sanity_async_fifo.log]` |
| `fifo_*_agt_top/`, `tb/`, `test/`, `sim/Makefile` | Agent-generated per Part 5/6 (`Approve G1`, `Approve g2`), local UVM compile verified (`0` errors); runtime review **Not done** | Pending commit / `G3` |

---

## 14. Repository Layout
```text
Async_Fifo/
  rtl/                      # Frozen Verilog-2001 RTL (read-only, tag rtl-freeze-v1)
  sim_design/               # Stage D5 Verilog-2001 sanity TB and logs/
  fifo_wr_prod_agt_top/     # Active write-producer UVM agent (8 files)
  fifo_rd_cons_agt_top/     # Active read-consumer UVM agent (8 files)
  tb/                       # Interfaces, SVA bind, env, scoreboard, coverage, virtual seqs, top.sv
  test/                     # fifo_test_pkg.sv & fifo_vtest_lib.sv
  sim/                      # VCS + Questa Makefile (logs/, waves/, cov/ git-ignored)
  docs/                     # Specs, D6 signoff, V-plan, waves/*.svg, architecture, status, changelog, references
  .gitignore
  README.md
```

---

## 15. References
See `[docs/references.md]` (`[1]` Cummings SNUG 2002 Async FIFO, `[2]` IEEE 1364-2001 Verilog, `[3]` IEEE 1800 / UVM 1.2, `[4]` project specs/plans).

---

## 16. Revision History
| Date | Milestone | Commit / Tag | Notes |
|---|---|---|---|
| 2026-12-12 | Initial `D1`–`D6` design + RTL freeze (`rtl-freeze-v1`) | `[commit 20dc06d]` | Clean 5-module Verilog-2001 RTL, `D5` sanity PASS (`559` wr/rd), `D6` signoff |
| 2026-12-12 | `P0`–`P3` verification plan, architecture, and UVM/SVA TB compile | Uncommitted on `main` | `docs/vplan.md`, `docs/waves/*.svg`, `docs/architecture.md`, full UVM TB compiled locally |
