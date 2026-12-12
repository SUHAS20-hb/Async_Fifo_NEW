# Async FIFO Verification Specification (Phase 0 Decisions)

**Mode:** `VERIFY` | **Baseline Tag:** `rtl-freeze-v1` (locked read-only)  
**Derived From:** [arch_spec.md](file:///c:/Users/Hp/Documents/Async_Fifo/docs/arch_spec.md) (`Approve D1`), [uarch_spec.md](file:///c:/Users/Hp/Documents/Async_Fifo/docs/uarch_spec.md) (`APPROVE D2`), [signoff_report.md](file:///c:/Users/Hp/Documents/Async_Fifo/docs/signoff_report.md) (`APPROVE FZ`)  
**Date:** 2026-12-12  

*(Per Part 3.4 & Part 4.1: Facts below are copied directly from `docs/arch_spec.md` without reinterpretation. Any spec clarification during `VERIFY` must be approved by the human and logged with a date here.)*

---

## 1. Project Card (Part 1)

| Field | Value |
|---|---|
| **Project prefix `<proj>`** | `fifo` (env-level files: `fifo_env_config`, `fifo_tb`, `fifo_scoreboard`, `fifo_coverage`, `fifo_test_pkg`, `fifo_vtest_lib`) |
| **Design under test** | `async_fifo` — Dual-clock asynchronous FIFO (`DATA_WIDTH = 8`, `ADDR_WIDTH = 7`, `DEPTH = 128`, Verilog-2001) |
| **Source of DUT** | 5-module Verilog-2001 RTL (`rtl/async_fifo.v`, `w_ptr_handler.v`, `r_ptr_handler.v`, `cdc_sync.v`, `fifo_mem.v`, `async_fifo_defs.vh`) tagged `rtl-freeze-v1` |
| **Minimum scope** | Reset values; single & back-to-back writes/reads; async clock frequency/phase ratios (slow-wr/fast-rd, fast-wr/slow-rd, equal/skewed); `full`/`empty` backpressure; 1-cycle registered `overflow`/`underflow` pulses; registered `dout` hold behavior; pointer MSB wrap-around (`> 256` transfers); simultaneous read & write |
| **Stretch scope** | Parameterized width/depth sweeps (`DATA_WIDTH = 16`/`32`, `ADDR_WIDTH = 4`), simultaneous mid-operation reset recovery (`w_res=0, r_res=0`) |
| **Out of scope** *(from `arch_spec.md` §2.2)* | Non-power-of-2 FIFO depths; `ADDR_WIDTH < 2`; combinational / FWFT `dout` mode; almost-full/almost-empty or live occupancy count output ports; single-domain mid-run reset while peer domain remains active (`CONFIRM` at G1 if any change) |
| **Interfaces and agents** *(Part 5 `<iface>_<role>`)* | `fifo_wr_if` -> `fifo_wr_prod` (active write producer on `fw_clk`/`w_res`); `fifo_rd_if` -> `fifo_rd_cons` (active read consumer on `fr_clk`/`r_res`); clocks and resets generated in `tb/top.sv` |
| **Number of DUT instances `no_of_duts`** | `1` (preserving reference repo `no_of_duts` dynamic array pattern) |
| **Simulator** | Synopsys VCS primary (UVM-1.2 + Verdi `-debug_access+all -kdb`) and ModelSim/Questa secondary (`sim/Makefile` supports both; `CONFIRM` target UVM environment before P3) |
| **Methodology** | SystemVerilog + UVM (1.1d / 1.2) + SVA assertions with paired `cover` properties |
| **Reset** | Active-low asynchronous (`w_res`, `r_res`), asserted together at startup for `>= 5` cycles of the slower clock (`arch_spec.md` §3.1) |
| **Coverage goal** | 100% of functional coverpoints/crosses defined in `docs/vplan.md`, all SVA assertions passing with every paired `cover` hit |
| **RTL authorship** | Frozen synthesizable Verilog-2001 baseline (`rtl-freeze-v1`, derived from `2df04cb` and verified at `D5`–`D6`) |
| **TB authorship** | Agent builds one component per run following Part 5/6; human reviews each component; contribution log maintained in `README.md` |

---

## 2. Phase 0 Decisions Table (Part 4.1)

| Decision | Record |
|---|---|
| **DUT** | `async_fifo` (`rtl/*.v`), locked baseline git tag `rtl-freeze-v1` |
| **Scope** | Minimum (must finish for G4 sign-off) vs. Stretch (`param` sweep, `mid_reset` — optional/explicitly tracked) |
| **Fault model** | DUT detects illegal write-on-full (`overflow <= w_en && full`, 1 `fw_clk` pulse) and illegal read-on-empty (`underflow <= r_en && empty`, 1 `fr_clk` pulse) without corrupting memory or pointers. Testbench injects bad/fault items via `xtn_type` knobs in agent sequences (`BAD_OVF` / `BAD_UDF`). |
| **Checkers** | `fifo_scoreboard` with independent golden FIFO reference model (checking write acceptance/overflow, read acceptance/underflow, `dout` data equality & idle hold, end-of-test leftover check in `check_phase`) + SVA protocol/flag properties in `fifo_wr_if.sv` and `fifo_rd_if.sv` (each `assert` paired with `cover`). |
| **Coverage goals** | Write/read enable x `full`/`empty`, simultaneous R/W across occupancy zones, `overflow`/`underflow` pulses, `din`/`dout` corner data (`8'h00`, `8'hFF`, `8'hAA`, `8'h55`, walking bits, random), clock ratio/phase scenarios, wrap-around across lap boundaries. Never chase combinational/internal CDC delays beyond spec bounds or shrink Phase 1 bins. |
| **Reset** | Startup reset mandatory (`Minimum`). Simultaneous mid-operation reset (`w_res=0 && r_res=0`) in `Stretch` scope. Single-domain reset while peer runs is explicitly excluded (`Out of scope`). |
| **Authorship** | Agent authors V-plan (`P1`), Test Architecture (`P2`), and UVM components (`P3`, one component per run) under human review gates `G1`–`G4`. Human owns RTL changes (only via `docs/bug_reports/BUG-nn.md` triage and `docs/changelog.md`). |

---

## 3. Copied Architecture Contract (From `docs/arch_spec.md`)

### 3.1 Parameters & Sizing
- `DATA_WIDTH = 8` (`>= 1`; default `8`)
- `ADDR_WIDTH = 7` (`>= 2`; `DEPTH = 1 << ADDR_WIDTH = 128`, `PTR_WIDTH = ADDR_WIDTH + 1 = 8`)
- Depth equation (`arch_spec.md` §3.3): $D_{\min} = B - \left\lfloor B \cdot \frac{f_r \cdot d_r}{f_w \cdot d_w} \right\rfloor$ ($128$ stores burst $B = 160$ at $f_w = 100\text{ MHz}$, $f_r = 28.57\text{ MHz}$).
- MTBF synchronizer equation (`arch_spec.md` §3.4): $\text{MTBF} = \frac{e^{t_{\text{res}} / \tau}}{T_0 \cdot f_{\text{clk}} \cdot f_{\text{data}}}$, $t_{\text{res}} = (N - 1) T_{\text{clk}} - t_{\text{su}}$ with $N = 2$ stages.

### 3.2 Pin & Latency Contract
| Signal | Dir (DUT view) | Width | Clock domain | Reset value (`w_res=0, r_res=0`) | Spec timing / behavior |
|---|---|---|---|---|---|
| `fw_clk` | `input` | `1` | Write clock | N/A | Asynchronous free-running write clock |
| `fr_clk` | `input` | `1` | Read clock | N/A | Asynchronous free-running read clock |
| `w_res` | `input` | `1` | Async (`fw_clk`) | N/A | Active-low async write reset |
| `r_res` | `input` | `1` | Async (`fr_clk`) | N/A | Active-low async read reset |
| `w_en` | `input` | `1` | `fw_clk` | N/A | Write strobe; accepted when `w_en && !full` |
| `r_en` | `input` | `1` | `fr_clk` | N/A | Read strobe; accepted when `r_en && !empty` |
| `din` | `input` | `DATA_WIDTH` | `fw_clk` | N/A | Write data input |
| `full` | `output` | `1` | `fw_clk` | `1'b0` | Asserts 1 `fw_clk` cycle after filling write; clears ~2–3 `fw_clk` cycles (3–4 edges incl. phase) after `g_rptr` advances |
| `empty` | `output` | `1` | `fr_clk` | `1'b1` | Asserts 1 `fr_clk` cycle after draining read; clears ~2–3 `fr_clk` cycles (3–4 edges incl. phase) after `g_wptr` advances |
| `overflow` | `output` | `1` | `fw_clk` | `1'b0` | 1-cycle registered pulse after any `posedge fw_clk` where `w_en && full` |
| `underflow` | `output` | `1` | `fr_clk` | `1'b0` | 1-cycle registered pulse after any `posedge fr_clk` where `r_en && empty` |
| `dout` | `output` | `DATA_WIDTH` | `fr_clk` | `{DATA_WIDTH{1'b0}}` | Registered read output (`1` `fr_clk` latency on `r_en && !empty`; holds prior value otherwise) |
