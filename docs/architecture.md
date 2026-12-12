# Async FIFO UVM Testbench Architecture (Phase 2 — Gate G2)

**Mode:** `VERIFY` | **Baseline Tag:** `rtl-freeze-v1` | **Gate:** `G2` (**APPROVED via `Approve g2`**)  
**Parent Docs:** [spec.md](file:///c:/Users/Hp/Documents/Async_Fifo/docs/spec.md), [vplan.md](file:///c:/Users/Hp/Documents/Async_Fifo/docs/vplan.md) (`Approve G1`)  
**Date:** 2026-12-12

---

## 2.1 Agent Decision Table (Part 5.2)

| DUT Interface | Agent (`<iface>_<role>`) | Active / Passive | Why |
|---|---|---|---|
| Write port (`fw_clk`, `w_res`, `w_en`, `din`, `full`, `overflow`) | `fifo_wr_prod` (`fifo_wr_prod_agt_top/`) | **Active** (sequencer, driver, monitor) | Testbench acts as write producer: drives `w_en` and `din` stimulus, observes `full` and `overflow` responses |
| Read port (`fr_clk`, `r_res`, `r_en`, `empty`, `underflow`, `dout`) | `fifo_rd_cons` (`fifo_rd_cons_agt_top/`) | **Active** (sequencer, driver, monitor) | Testbench acts as read consumer: drives `r_en` read requests, observes `empty`, `underflow`, and `dout` |
| Clocks & resets (`fw_clk`, `fr_clk`, `w_res`, `r_res`) | None | Generated in `tb/top.sv` | Free-running clocks and async resets are infrastructure controlled via `top.sv` / runtime switches |

---

## 2.2 Testbench Structure & Transaction Flow Diagrams

### Environment Architecture (`fifo_tb`)

```mermaid
flowchart LR
    TEST["fifo_*_test (uvm_test)"] --> VSQ["fifo_virtual_sequencer"]
    subgraph ENV["fifo_tb (uvm_env)"]
        VSQ --> WSQR
        VSQ --> RSQR
        subgraph WR_AGT["fifo_wr_prod_agt_top[i] / fifo_wr_prod_agent"]
            WSQR["fifo_wr_prod_sequencer"] --> WDRV["fifo_wr_prod_driver"]
            WMON["fifo_wr_prod_monitor"]
        end
        subgraph RD_AGT["fifo_rd_cons_agt_top[i] / fifo_rd_cons_agent"]
            RSQR["fifo_rd_cons_sequencer"] --> RDRV["fifo_rd_cons_driver"]
            RMON["fifo_rd_cons_monitor"]
        end
        SB["fifo_scoreboard (fifo_wr_h, fifo_rd_h)"]
        COV["fifo_coverage"]
    end
    DUT["async_fifo (DUT, rtl-freeze-v1) + fifo_sva bind"]
    WDRV -- "fifo_wr_if: w_en, din" --> DUT
    DUT -- "fifo_wr_if: full, overflow" --> WMON
    RDRV -- "fifo_rd_if: r_en" --> DUT
    DUT -- "fifo_rd_if: empty, underflow, dout" --> RMON
    WMON -- "monitor_port" --> SB
    RMON -- "monitor_port" --> SB
    WMON -- "monitor_port" --> COV
    RMON -- "monitor_port" --> COV
```

### One Transfer Flow Through the Testbench

```mermaid
sequenceDiagram
    participant T as Test & Virtual Sequence
    participant WD as fifo_wr_prod_driver
    participant DUT as async_fifo (DUT)
    participant WM as fifo_wr_prod_monitor
    participant RD as fifo_rd_cons_driver
    participant RM as fifo_rd_cons_monitor
    participant SB as fifo_scoreboard

    T->>WD: fifo_wr_xtn (w_en, din, delay)
    WD->>DUT: Drive w_en & din on drv_cb (@posedge fw_clk)
    WM->>WM: Sample request @posedge fw_clk, overflow @negedge fw_clk
    WM->>SB: Broadcast observed fifo_wr_xtn via monitor_port
    Note over SB: If reset=0 flush queue; if w_en && !full push din; if w_en && full expect ovf=1
    T->>RD: fifo_rd_xtn (r_en, delay)
    RD->>DUT: Drive r_en on drv_cb (@posedge fr_clk)
    RM->>RM: Sample request @posedge fr_clk, dout/underflow @negedge fr_clk
    RM->>SB: Broadcast observed fifo_rd_xtn via monitor_port
    Note over SB: If r_en && !empty pop exp_q and compare dout; if r_en && empty expect udf=1 & dout hold
```

---

## 2.3 Component & File Inventory (Folder Layout Follows Part 7)

All classes follow Part 6 (`extern` prototypes with out-of-class bodies and banner comments, `super.build_phase(phase)` first, `sprint()` at `UVM_LOW` in drivers/monitors, `do_print` printing every field, and `report_phase` counters).

| Component | File Path | Job | Must Not |
|---|---|---|---|
| TB definitions | `tb/tb_defs.sv` | Width macros (`` `FIFO_DATA_W ``, `` `FIFO_ADDR_W ``, `` `FIFO_DEPTH ``), `wr_xtn_e` / `rd_xtn_e` enums, `clk_regime_e`, global timeout macro | Contain instances or sequences |
| Write interface | `tb/fifo_wr_if.sv` | Bundles `fw_clk`, `w_res`, `w_en`, `din`, `full`, `overflow`; `drv_cb`, `mon_cb`, `post_cb`, modports, SVA `A-01..A-05, A-09` | Contain test or scoreboard logic |
| Read interface | `tb/fifo_rd_if.sv` | Bundles `fr_clk`, `r_res`, `r_en`, `empty`, `underflow`, `dout`; `drv_cb`, `mon_cb`, `post_cb`, modports, SVA `A-02..A-03, A-06..A-08` | Contain test or scoreboard logic |
| Bound CDC SVA | `tb/fifo_sva.sv` | Binds read-only to `async_fifo`; hosts `A-10..A-12` (`!(full && empty)`, 1-bit Gray steps, CDC release covers) | Modify RTL signals or drive pins |
| Write transaction | `fifo_wr_prod_agt_top/fifo_wr_xtn.sv` | Randomizable write unit (`w_en`, `din`, `xtn_type`, `xtn_delay`) + observed (`full`, `overflow`, `w_res`) | Touch interface pins directly |
| Write agent config | `fifo_wr_prod_agt_top/fifo_wr_prod_agent_config.sv` | Holds `virtual fifo_wr_if vif`, `is_active`, `drv_data_sent_cnt`, `mon_rcvd_xtn_cnt` | Instantiate components |
| Write sequencer | `fifo_wr_prod_agt_top/fifo_wr_prod_sequencer.sv` | Empty `uvm_sequencer #(fifo_wr_xtn)` | Hold scenario/test logic |
| Write driver | `fifo_wr_prod_agt_top/fifo_wr_prod_driver.sv` | Gets `fifo_wr_xtn`, prints via `sprint()` (`UVM_LOW`, ID `FIFO_WR_PROD_DRIVER`), honors `xtn_delay`, drives `w_en`/`din` | Check results or compare data |
| Write monitor | `fifo_wr_prod_agt_top/fifo_wr_prod_monitor.sv` | Samples valid write-clock cycles, builds `fifo_wr_xtn`, prints via `sprint()` (`UVM_LOW`, ID `FIFO_WR_PROD_MONITOR`), writes `monitor_port` | Drive DUT pins |
| Write agent | `fifo_wr_prod_agt_top/fifo_wr_prod_agent.sv` | Always creates monitor; creates driver + sequencer when `m_cfg.is_active == UVM_ACTIVE` | Contain test sequences |
| Write agt_top | `fifo_wr_prod_agt_top/fifo_wr_prod_agt_top.sv` | `uvm_env` wrapper instantiating `agnth`; clean `build_phase` | Print topology in `run_phase` |
| Write sequences | `fifo_wr_prod_agt_top/fifo_wr_prod_seqs.sv` | Base + directed/fault/random write sequences checking `randomize()` return values | Touch pins directly |
| Read transaction | `fifo_rd_cons_agt_top/fifo_rd_xtn.sv` | Randomizable read unit (`r_en`, `xtn_type`, `xtn_delay`) + observed (`empty`, `underflow`, `dout`, `r_res`) | Touch interface pins directly |
| Read agent config | `fifo_rd_cons_agt_top/fifo_rd_cons_agent_config.sv` | Holds `virtual fifo_rd_if vif`, `is_active`, `drv_data_sent_cnt`, `mon_rcvd_xtn_cnt` | Instantiate components |
| Read sequencer | `fifo_rd_cons_agt_top/fifo_rd_cons_sequencer.sv` | Empty `uvm_sequencer #(fifo_rd_xtn)` | Hold scenario/test logic |
| Read driver | `fifo_rd_cons_agt_top/fifo_rd_cons_driver.sv` | Gets `fifo_rd_xtn`, prints via `sprint()` (`UVM_LOW`, ID `FIFO_RD_CONS_DRIVER`), honors `xtn_delay`, drives `r_en` | Check `dout` values |
| Read monitor | `fifo_rd_cons_agt_top/fifo_rd_cons_monitor.sv` | Samples read cycles (`r_en` pre-edge + `dout`/`underflow` @negedge), prints `sprint()` (`UVM_LOW`, ID `FIFO_RD_CONS_MONITOR`), writes `monitor_port` | Drive DUT pins |
| Read agent | `fifo_rd_cons_agt_top/fifo_rd_cons_agent.sv` | Always creates monitor; creates driver + sequencer when `m_cfg.is_active == UVM_ACTIVE` | Contain test sequences |
| Read agt_top | `fifo_rd_cons_agt_top/fifo_rd_cons_agt_top.sv` | `uvm_env` wrapper instantiating `agnth` | Print topology in `run_phase` |
| Read sequences | `fifo_rd_cons_agt_top/fifo_rd_cons_seqs.sv` | Base + directed/fault/random read sequences checking `randomize()` return values | Touch pins directly |
| Env config | `tb/fifo_env_config.sv` | `no_of_duts`, feature flags (`has_fifo_wr_prod_agent`, `has_fifo_rd_cons_agent`, `has_scoreboard`, `has_virtual_sequencer`, `has_functional_coverage`), agent config arrays, clock regime metadata | Build agents directly |
| Virtual sequencer | `tb/fifo_virtual_sequencer.sv` | Dynamic arrays `wr_seqrh[]`, `rd_seqrh[]` and `m_cfg` handle | Generate pin activity |
| Virtual sequences | `tb/fifo_virtual_seqs.sv` | `fifo_vbase_seq` + scenario virtual sequences coordinating writes & reads | Check scoreboard results |
| Scoreboard + Ref | `tb/fifo_scoreboard.sv` | Dual `uvm_tlm_analysis_fifo` (`fifo_wr_h`, `fifo_rd_h`), golden queue `exp_q[$]`, overflow/underflow/data/hold checking, `check_phase` & `report_phase` | Drive pins or ignore mismatches |
| Functional coverage | `tb/fifo_coverage.sv` | `uvm_subscriber` / analysis exports for write, read, and model occupancy covergroups (`option.per_instance = 1;`) | Alter pass/fail verdicts |
| Env (`fifo_tb`) | `tb/fifo_tb.sv` | Builds dynamic agent wrapper arrays, virtual sequencer, scoreboard, coverage; sets index-specific `uvm_config_db` paths | Contain scenario logic |
| Top harness | `tb/top.sv` | Generates `fw_clk`/`fr_clk` & `w_res`/`r_res`, instantiates `fifo_wr_if`, `fifo_rd_if`, `async_fifo` DUT + `fifo_sva` bind, sets `"fifo_wr_vif_0"` / `"fifo_rd_vif_0"`, calls `run_test()` | Contain UVM classes |
| Test package | `test/fifo_test_pkg.sv` | Strict Part 6.9 ordered `` `include `` package wrapper | Contain standalone `module` |
| Test library | `test/fifo_vtest_lib.sv` | `fifo_base_test` (topology in `end_of_elaboration_phase`, `config_fifo()`, global timeout) + all scenario tests | Put protocol driving inside tests |
| Sim Makefile | `sim/Makefile` | VCS (primary: `-debug_access+all -kdb` + `VERDI_HOME`) + Questa/ModelSim targets, `regress`, `report`/`cov` | Modify RTL or waive errors |

---

## 2.4 Configuration, Virtual Interface, and DB Key Plan

- **Env config flags (`tb/fifo_env_config.sv`):**
  - `int no_of_duts = 1;`
  - `bit has_fifo_wr_prod_agent = 1'b1;`
  - `bit has_fifo_rd_cons_agent = 1'b1;`
  - `bit has_scoreboard = 1'b1;`
  - `bit has_virtual_sequencer = 1'b1;`
  - `bit has_functional_coverage = 1'b1;`
  - `fifo_wr_prod_agent_config m_wr_cfg[];`
  - `fifo_rd_cons_agent_config m_rd_cfg[];`
  - `clk_regime_e clk_regime;` (read from `+CLK_MODE=` plusarg in `top.sv` / `fifo_base_test` so `fifo_coverage` accurately samples `C-09`).
- **Config DB keys & index-specific paths (fixes Lab09 `"*"` wildcard bug):**
  - Top sets interfaces per DUT instance `0`:
    - `uvm_config_db#(virtual fifo_wr_if)::set(null, "*", "fifo_wr_vif_0", wr_if);`
    - `uvm_config_db#(virtual fifo_rd_if)::set(null, "*", "fifo_rd_vif_0", rd_if);`
  - `fifo_base_test::config_fifo()` retrieves `"fifo_wr_vif_%0d"` and `"fifo_rd_vif_%0d"`, stores them inside `m_cfg.m_wr_cfg[i]` and `m_cfg.m_rd_cfg[i]`, and pushes `m_cfg` under key `"fifo_env_config"`.
  - `fifo_tb::build_phase` calls `super.build_phase(phase)` **first**, fetches `"fifo_env_config"`, and passes each agent config using **exact index-specific hierarchy paths**:
    - `uvm_config_db#(fifo_wr_prod_agent_config)::set(this, $sformatf("wr_agt_toph[%0d]*", i), "fifo_wr_prod_agent_config", m_cfg.m_wr_cfg[i]);`
    - `uvm_config_db#(fifo_rd_cons_agent_config)::set(this, $sformatf("rd_agt_toph[%0d]*", i), "fifo_rd_cons_agent_config", m_cfg.m_rd_cfg[i]);`
  - Every `uvm_config_db::get()` failure aborts immediately with `"cannot get() m_cfg from uvm_config_db. Have you set() it?"`.

---

## 2.5 Transaction Design & Interface Clocking / Assertion Hosting

### Transaction Fields (`do_print` Prints Every Field)
1. **`fifo_wr_xtn`** (`extends uvm_sequence_item`):
   - `rand bit w_en;`
   - `rand bit [FIFO_DATA_W-1:0] din;`
   - `rand wr_xtn_e xtn_type;` (`WR_GOOD`, `WR_BAD_OVF`, `WR_IDLE`)
   - `rand int unsigned xtn_delay;` (`0..8` idle `fw_clk` cycles honored by driver before asserting request)
   - Non-`rand` observed: `bit full; bit overflow; bit w_res;`
   - Named constraint blocks (`c_delay_range`, `c_valid_w_en`, `c_data_dist` weighted across corner bytes + uniform random).
2. **`fifo_rd_xtn`** (`extends uvm_sequence_item`):
   - `rand bit r_en;`
   - `rand rd_xtn_e xtn_type;` (`RD_GOOD`, `RD_BAD_UDF`, `RD_IDLE`)
   - `rand int unsigned xtn_delay;` (`0..8` idle `fr_clk` cycles honored by driver before asserting request)
   - Non-`rand` observed: `bit empty; bit underflow; logic [FIFO_DATA_W-1:0] dout; bit r_res;`
   - Named constraint blocks (`c_delay_range`, `c_valid_r_en`).

### Clocking Blocks & Race-Free Sampling Policy (Part 6.5)
- **Write interface (`fifo_wr_if.sv`):**
  - `drv_cb @(posedge fw_clk)`: `default input #1 output #1;` — driver drives `w_en` and `din` safely after `posedge fw_clk` so DUT meets setup on the next edge; reads `full`, `overflow`, `w_res`.
  - `mon_cb @(posedge fw_clk)` (`default input #1 output #1;`) paired with `post_cb @(negedge fw_clk)` (`default input #1 output #1;`): Write monitor captures `{w_res, w_en, din, full}` right before `posedge fw_clk`, waits half a cycle for `@(vif.post_cb)` (`negedge fw_clk`) to capture settled registered `overflow` from that exact edge, prints with `sprint()`, and broadcasts on `monitor_port`.
  - Why this split (`Part 6.5` line 534): `full` reflects state *entering* the rising edge, whereas `overflow` registers *on* that rising edge; splitting pre-edge capture (`posedge`) and settled output capture (`negedge`) prevents 1-cycle latency ambiguity even on back-to-back writes.
- **Read interface (`fifo_rd_if.sv`):**
  - `drv_cb @(posedge fr_clk)`: `default input #1 output #1;` — driver drives `r_en`, samples `empty`, `underflow`, `dout`, `r_res`.
  - `mon_cb @(posedge fr_clk)` + `post_cb @(negedge fr_clk)`: Read monitor captures `{r_res, r_en, empty}` pre-edge at `mon_cb`, waits for `@(vif.post_cb)` (`negedge fr_clk`) to latch settled 1-cycle registered `{dout, underflow}` produced by that edge, prints with `sprint()`, and writes to `monitor_port` cleanly with zero missed back-to-back cycles.
- **Assertion hosting (`A-01`..`A-12`, all paired with `cover`):**
  - `fifo_wr_if.sv`: `A-01`, `A-03` (wr), `A-04`, `A-05`, `A-09`
  - `fifo_rd_if.sv`: `A-02`, `A-03` (rd), `A-06`, `A-07`, `A-08`
  - `fifo_sva.sv` (`bind async_fifo fifo_sva ...`): `A-10`, `A-11`, `A-12`

### Scoreboard Reference Checking Policy (`fifo_scoreboard.sv`)
- Uses golden FIFO queue `bit [FIFO_DATA_W-1:0] exp_q[$]` + `last_dout`.
- **Two parallel `forever` loops in `run_phase`:**
  - Write stream (`fifo_wr_h.get(wxtn)`): Reset low transitions flush `exp_q`; `w_res && w_en && !full` pushes `din` into `exp_q` and checks `!overflow`; `w_res && w_en && full` expects `overflow == 1` (`wr_ovf_cnt++`) without pushing; idle checks `!overflow`.
  - Read stream (`fifo_rd_h.get(rxtn)`): When `r_res && r_en && !empty`, pops `exp_q.pop_front()` (error if empty) and compares `dout === exp_word`, updating `last_dout`; when `r_res && r_en && empty`, expects `underflow == 1` and `dout === last_dout`; idle checks `!underflow` and `dout === last_dout`.
- **Race safety:** `fifo_wr_prod_monitor` posts after `negedge fw_clk`, while empty FIFO cannot clear `empty=0` across `u_sync_w2r` for `>=2` `fr_clk` edges—so `exp_q` never under-runs a legitimate DUT read across clock domains.
- **`check_phase` / `report_phase`:** Reports mismatch if `exp_q.size() != 0` or `fail_cnt > 0`; prints exact transaction counts.

---

## 2.6 Package Compile Order (`test/fifo_test_pkg.sv`, Part 6.9)

`fifo_test_pkg` imports `uvm_pkg::*`, includes `uvm_macros.svh`, and includes files in exact Part 6.9 dependency order:
1. `tb_defs.sv`
2. Agent transactions & configs:
   - `fifo_wr_xtn.sv`, `fifo_wr_prod_agent_config.sv`
   - `fifo_rd_xtn.sv`, `fifo_rd_cons_agent_config.sv`
3. `fifo_env_config.sv`
4. Agent components (`fifo_wr_prod` then `fifo_rd_cons`):
   - `fifo_wr_prod_driver.sv`, `fifo_wr_prod_monitor.sv`, `fifo_wr_prod_sequencer.sv`, `fifo_wr_prod_agent.sv`, `fifo_wr_prod_agt_top.sv`, `fifo_wr_prod_seqs.sv`
   - `fifo_rd_cons_driver.sv`, `fifo_rd_cons_monitor.sv`, `fifo_rd_cons_sequencer.sv`, `fifo_rd_cons_agent.sv`, `fifo_rd_cons_agt_top.sv`, `fifo_rd_cons_seqs.sv`
5. `fifo_virtual_sequencer.sv`, `fifo_virtual_seqs.sv`
6. `fifo_scoreboard.sv`, `fifo_coverage.sv`
7. `fifo_tb.sv`
8. `fifo_vtest_lib.sv`

*(Compiled alongside standalone modules/interfaces: `rtl/*.v`, `tb/fifo_wr_if.sv`, `tb/fifo_rd_if.sv`, `tb/fifo_sva.sv`, `test/fifo_test_pkg.sv`, `tb/top.sv`.)*

---

## 2.7 Test List Closing Traceability Matrix & Phase 3 Build Order

### Test List Closing `docs/vplan.md` §1.7

| Test Class Name | Scope | Traceability Features | Coverpoints Closed | Assertions Exercised |
|---|---|---|---|---|
| `fifo_reset_test` | Minimum | `F-01` | `C-01` | `A-01`, `A-02`, `A-03` |
| `fifo_smoke_rw_test` *(Gate G3 smoke)* | Minimum | `F-02` | `C-02`, `C-04`, `C-07`, `C-08` | `A-03`, `A-08`, `A-09` |
| `fifo_full_overflow_test` | Minimum | `F-03`, `F-08` | `C-02`, `C-03` | `A-04`, `A-05`, `A-09` |
| `fifo_empty_underflow_test` | Minimum | `F-04` | `C-04`, `C-05` | `A-06`, `A-07`, `A-08` |
| `fifo_sim_rw_test` | Minimum | `F-05` | `C-06`, `C-08` | `A-10` |
| `fifo_wraparound_test` | Minimum | `F-06`, `F-08` | `C-06`, `C-07` | `A-11` |
| `fifo_async_clocks_test` | Minimum | `F-07` | `C-09` | `A-11`, `A-12` |
| `fifo_rand_stress_test` | Minimum | `F-02`..`F-08` | `C-02`..`C-09` (100% minimum bins) | `A-01`..`A-12` |
| `fifo_param_sweep_test` | Stretch | `F-09` | `C-10` (`param_geom`) | `A-01`..`A-11` |
| `fifo_mid_reset_test` | Stretch | `F-10` | `C-01`, `C-10` (`mid_rst`) | `A-01`, `A-02` |

### Phase 3 Incremental Build Order (Part 4.4 / Part 8.10 — One Component Per Run)
1. `tb/tb_defs.sv`, `tb/fifo_wr_if.sv`, `tb/fifo_rd_if.sv` (interfaces first without assertions, or with SVA in step 6 per Part 4.4).
2. Agent folders via `/new-agent`: `fifo_wr_prod_agt_top/`, `fifo_rd_cons_agt_top/` (8 empty file skeletons each).
3. Transactions & configs (`fifo_wr_xtn`, `fifo_wr_prod_agent_config`, `fifo_rd_xtn`, `fifo_rd_cons_agent_config`, `fifo_env_config`).
4. `fifo_wr_prod` components one per run (sequencer -> driver -> monitor -> agent -> agt_top -> seqs).
5. `fifo_rd_cons` components one per run (sequencer -> driver -> monitor -> agent -> agt_top -> seqs).
6. Add SVA assertions + paired covers to `fifo_wr_if.sv`, `fifo_rd_if.sv`, and `tb/fifo_sva.sv`.
7. `tb/fifo_scoreboard.sv`, `tb/fifo_virtual_sequencer.sv`, `tb/fifo_virtual_seqs.sv`.
8. `tb/fifo_coverage.sv`, `tb/fifo_tb.sv`, `test/fifo_test_pkg.sv`, `test/fifo_vtest_lib.sv` (`fifo_base_test`), `tb/top.sv`, `sim/Makefile`.
9. Gate `G3` smoke test (`fifo_smoke_rw_test`, verify topology print & driver/monitor `sprint()` prints).
10. Directed, fault, random multi-seed regression, and coverage closure (`Gate G4` + `README.md`).

---

## 2.8 Open Question (Gate G2)

- [x] **UVM compilation environment & Phase 3 build cadence:**  
  **Resolution (`Approve g2`):** Keep this Part 5/6 architecture (`fifo_wr_prod`, `fifo_rd_cons`, `fifo_tb`), check local ModelSim ASE 20.1 UVM support alongside Step 1, and begin Phase 3 (`P3`) one component per run.
