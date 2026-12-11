# Async FIFO Verification Plan (Phase 1)

**Status:** Phase 1 Complete — **Awaiting Gate 1 Human Review** before Phase 2 (`docs/architecture.md`).  
**Source of Truth:** [docs/spec.md](spec.md) | **DUT:** [rtl/Async_fifo_rtl.sv](../rtl/Async_fifo_rtl.sv) (`async_fifo`)

---

## How to Read This Verification Plan (Plain Overview)

A **Verification Plan (V-plan)** turns the specification into a concrete checklist so nothing gets missed or tested twice by accident:

1. **Features (`F-01` – `F-10`):** *What* the FIFO must do (must-have core rules vs. optional stretch goals).
2. **Signals (§1.2):** *Which pins* connect to the write and read clock domains, plus their widths and reset states.
3. **Waveforms (`W-01` – `W-08`):** *What the signals should look like over time* for each scenario (with diagrams in `docs/waves/`).
4. **Coverpoints (`C-01` – `C-12`):** *What scenarios we must prove actually happened* during simulation (functional coverage bins).
5. **Assertions (`A-01` – `A-09`):** *Always-on protocol rules* checked every clock edge, each paired with a `cover` property so we prove the rule actually ran rather than passing by staying idle.
6. **Traceability (§1.7):** One table tying every **Feature -> Waveform -> Coverpoint -> Assertion -> Checker -> Test -> Status**.

---

## 1.1 Features

| ID | Feature | Spec Reference | Priority | Plain Takeaway & Technical Rule |
|---|---|---|---|---|
| **F-01** | Reset & Initial State | `spec.md` §2, §3.2 | `must` | Asserting `w_res=0` and `r_res=0` clears memory, pointers, and `dout=8'h00`, forces `full=0` and `empty=1`, and keeps all outputs X-free after reset release. |
| **F-02** | Single & Burst Write/Read Ordering with Registered `dout` | `spec.md` §1, §2, §3.3 | `must` | Accepted writes (`w_en && !full` on `posedge fw_clk`) come out in exact FIFO order on accepted reads (`r_en && !empty` on `posedge fr_clk`), with `dout` updating on the `fr_clk` edge immediately after acceptance (1-cycle read latency). |
| **F-03** | Full Flag Assertion & Overflow Write Protection | `spec.md` §1, §2, §3.3 | `must` | Writing `DEPTH = 128` items without reading asserts `full=1`; further writes with `w_en=1` while `full=1` are ignored—`b_wptr`/`g_wptr` freeze and none of the 128 stored bytes are overwritten. |
| **F-04** | Empty Flag Assertion & Underflow Read Protection | `spec.md` §1, §2, §3.3 | `must` | Draining all items asserts `empty=1`; further reads with `r_en=1` while `empty=1` are ignored—`b_rptr`/`g_rptr` freeze and `dout` holds its previous value. |
| **F-05** | Pointer Wrap-Around (`DEPTH` & `2*DEPTH` Boundaries) | `spec.md` §1, §2 | `must` | Continuous streaming past `128` (`b_ptr: 8'h7F -> 8'h80`) and `256` (`b_ptr: 8'hFF -> 8'h00`) wraps smoothly across the extra MSB phase bit with zero aliasing or false `full`/`empty`. |
| **F-06** | Simultaneous Read/Write Across Asymmetric Clock Ratios | `spec.md` §2, §3.3 | `must` | Concurrent writes and reads under fast-write/slow-read, near-equal shifted clocks, and slow-write/fast-read maintain exact data order; 2-FF CDC sync lag may keep `full`/`empty` high ~2–3 dest cycles (safe/conservative), never missing `full` or dropping `empty` early. |
| **F-07** | Data Integrity Across Corner & Random Bit Patterns | `spec.md` §2 | `must` | Extreme bit patterns (`8'h00`, `8'hFF`, `8'hAA`, `8'h55`, walking-1, walking-0) and constrained-random payloads pass through `mem` and `dout` bit-for-bit intact. |
| **F-08** | Gray-Code Single-Bit CDC Transition Invariant | `spec.md` §1, §2 | `must` | Out of reset, `g_wptr` (on `fw_clk`) and `g_rptr` (on `fr_clk`) change at most **1 bit** per clock cycle so 2-FF CDC synchronizers never sample multi-bit transition skew. |
| **F-09** | Parameterized Width & Depth Scaling | `spec.md` §2, §3.1 | `stretch` | Non-default `DATA_WIDTH` (`16`, `32`) and `ADDR_WIDTH` (`3`, `4`, `5`; always `>= 2`) scale `DEPTH = 1 << ADDR_WIDTH` and data path width properly. |
| **F-10** | Simultaneous Mid-Operation Reset Recovery | `spec.md` §2 | `stretch` | Asserting `w_res=0` and `r_res=0` together during active traffic cleanly discards unread contents (`full=0`, `empty=1`, `dout=0`) so subsequent traffic passes without stale data. *(Single-sided reset is out of scope.)* |

---

## 1.2 Signals

Signals are split into the two independent clock/reset domains on `async_fifo`. All directions are from the **DUT's point of view**.

### Interface 1: Write Domain (`fw_clk`, `w_res`)

| Signal | Direction (DUT view) | Width | Meaning | Reset value (`w_res = 0`) |
|---|---|---|---|---|
| `fw_clk` | `input` | `1` | Write domain clock; write requests and `full` register update on `posedge fw_clk`. | — |
| `w_res` | `input` | `1` | Active-low asynchronous write reset (`0` resets `b_wptr`, `g_wptr`, sync FFs, `full`, and clears `mem`). | — |
| `w_en` | `input` | `1` | Write enable; stores `din` and advances write pointer iff `w_en && !full` at `posedge fw_clk`. | — |
| `din` | `input` | `DATA_WIDTH` (`8`) | Write payload byte presented on `fw_clk` when `w_en == 1`. | — |
| `full` | `output` | `1` | Registered full flag in `fw_clk` domain (`1` = FIFO full, writes blocked). | `1'b0` |

### Interface 2: Read Domain (`fr_clk`, `r_res`)

| Signal | Direction (DUT view) | Width | Meaning | Reset value (`r_res = 0`) |
|---|---|---|---|---|
| `fr_clk` | `input` | `1` | Read domain clock; read requests, `dout`, and `empty` register update on `posedge fr_clk`. | — |
| `r_res` | `input` | `1` | Active-low asynchronous read reset (`0` resets `b_rptr`, `g_rptr`, sync FFs, `empty`, and `dout`). | — |
| `r_en` | `input` | `1` | Read enable; latches `mem[b_rptr[6:0]]` into `dout` and advances read pointer iff `r_en && !empty` at `posedge fr_clk`. | — |
| `empty` | `output` | `1` | Registered empty flag in `fr_clk` domain (`1` = FIFO empty, reads blocked). | `1'b1` |
| `dout` | `output reg` | `DATA_WIDTH` (`8`) | Registered read payload; updates after `posedge fr_clk` when `r_en && !empty`, holds previous value otherwise. | `{DATA_WIDTH{1'b0}}` (`8'h00`) |

---

## 1.3 Waveforms

Each waveform below shows the exact cycle timing required by `spec.md`. SVG timing diagrams live under `docs/waves/`.

| ID | Scenario | What the waveform must show | Image file | Spec reference |
|---|---|---|---|---|
| **W-01** | Startup Async Reset & Idle Stability | `w_res=0` and `r_res=0` held for >= 4 slower clock cycles immediately force `full=0`, `empty=1`, `dout=8'h00`; after release with `w_en=0, r_en=0`, outputs remain steady and X-free. | [W-01.svg](waves/W-01.svg) | `spec.md` §2, §3.2 |
| **W-02** | Single Write, 2-FF CDC Sync Lag, and Registered Read | `w_en=1, din=8'hA5` advances `g_wptr` (`00->01`) on `fw_clk`; `empty` stays `1` for ~2–3 `fr_clk` edges through `q0`/`sync_g_wptr` + `empty` reg, then drops to `0`; `r_en=1` sampled at `fr_clk` edge $k$ puts `8'hA5` on `dout` for edge $k+1$ while `empty` returns to `1`. | [W-02.svg](waves/W-02.svg) | `spec.md` §1, §3.3 |
| **W-03** | Fill to Full & Overflow Write Protection | 128 writes advance `b_wptr` to `8'h80` (`g_wptr=8'hC0`) and assert `full=1`; extra `w_en=1` pulses (`din=8'hDE`, `8'hAD`) while `full=1` leave `b_wptr`, `g_wptr`, and `mem[127]` (`8'hCE`) unchanged. | [W-03.svg](waves/W-03.svg) | `spec.md` §2, §3.3 |
| **W-04** | Drain to Empty & Underflow Read Protection | Reading the final entry latches `D_LAST` onto `dout` and asserts `empty=1` on the next edge; extra `r_en=1` pulses while `empty=1` leave `b_rptr`, `g_rptr`, and `dout=D_LAST` frozen. | [W-04.svg](waves/W-04.svg) | `spec.md` §2, §3.3 |
| **W-05** | Pointer Wrap-Around (`DEPTH` & `2*DEPTH`) | Streaming > 256 bytes crosses `8'h7F->8'h80` (`g_ptr: 8'h40->8'hC0`) and `8'hFF->8'h00` (`g_ptr: 8'h80->8'h00`) on both pointers with exactly 1-bit Gray steps and no false `full`/`empty`. | [W-05.svg](waves/W-05.svg) | `spec.md` §1, §2 |
| **W-06** | Simultaneous R/W Across Asymmetric Clocks | Fast `fw_clk` against slow `fr_clk` (and converse): after a read from full, `full` safely stays `1` for ~2–3 `fw_clk` edges until `g_rptr` syncs, while occupancy stays strictly `0 <= occ <= 128`. | [W-06.svg](waves/W-06.svg) | `spec.md` §2, §3.3 |
| **W-07** | Parameterized Width/Depth Variant *(stretch)* | `DATA_WIDTH=16, ADDR_WIDTH=3 (DEPTH=8)` asserts `full=1` at `b_wptr=4'h8` (`g_wptr=4'hC`) and transfers all 16 bits cleanly. | [W-07.svg](waves/W-07.svg) | `spec.md` §2, §3.1 |
| **W-08** | Simultaneous Mid-Operation Reset Recovery *(stretch)* | `w_res=0` and `r_res=0` asserted together mid-stream immediately clear `full->0`, `empty->1`, `dout->8'h00`, discarding old entries so post-reset writes/reads match `NEW_0` cleanly. | [W-08.svg](waves/W-08.svg) | `spec.md` §2 |

---

## 1.4 Coverpoints

**Why we separate write-domain and read-domain sampling:** Because `fw_clk` and `fr_clk` are independent, `full` (write clock) and `empty` (read clock) can briefly both equal `1` during a fast drain when the write clock is slow (until `fw_clk` sees the updated `g_rptr`). Sampling each side in its own clock domain avoids false `illegal_bins` on asynchronous skew.

| ID | Feature | Coverpoint or cross | Bins | Illegal or ignore bins (with reason) |
|---|---|---|---|---|
| **C-01** | F-01 | Reset polarity & post-reset flags (`{w_res, r_res}` × `{full, empty}`) | `in_reset: {w_res=0, r_res=0, full=0, empty=1}`; `released_idle: {w_res=1, r_res=1, full=0, empty=1}` | `ignore_bins` before first simulation reset edge (`t = 0` startup X). |
| **C-02** | F-02, F-03 | Write handshake on `fw_clk` (`w_en` × `full`) | `idle_not_full (0,0)`, `write_accept (1,0)`, `idle_full (0,1)`, `write_overflow_attempt (1,1)` | None — all 4 combinations are valid and must be exercised. |
| **C-03** | F-02, F-04 | Read handshake on `fr_clk` (`r_en` × `empty`) | `idle_not_empty (0,0)`, `read_accept (1,0)`, `idle_empty (0,1)`, `read_underflow_attempt (1,1)` | None — all 4 combinations are valid and must be exercised. |
| **C-04** | F-02, F-06 | Simultaneous active R/W overlap (`w_en && !full` concurrent with `r_en && !empty` within overlapping window) | `sim_rw_mid` (both active while `0 < occ < DEPTH`), `sim_rw_near_empty` (`occ in 1..4`), `sim_rw_near_full` (`occ in 124..127`) | None (intentionally excludes cross-clock `{full==1, empty==1}` skew as an illegal bin). |
| **C-05** | F-02, F-03, F-04 | Scoreboard true occupancy level (`occ = write_count - read_count`) | `occ_empty (0)`, `occ_low (1..31)`, `occ_mid (32..95)`, `occ_high (96..127)`, `occ_full (128)` | `illegal_bins occ_oob` for `< 0` or `> DEPTH` (handled/flagged by scoreboard). |
| **C-06** | F-03, F-04 | Flag transitions (`full` and `empty`) | `full_rise (0=>1)`, `full_fall (1=>0)`, `empty_fall (1=>0)`, `empty_rise (0=>1)` | None. |
| **C-07** | F-05 | Pointer wrap-around transitions on `b_wptr` & `b_rptr` | `w_half_wrap (8'h7F=>8'h80)`, `w_full_wrap (8'hFF=>8'h00)`, `r_half_wrap (8'h7F=>8'h80)`, `r_full_wrap (8'hFF=>8'h00)` | None. |
| **C-08** | F-06 | Clock frequency ratio regimes | `fast_w_slow_r (fw_clk >= 3*fr_clk)`, `near_equal_shifted (~1:1 with phase skew)`, `slow_w_fast_r (fr_clk >= 3*fw_clk)` | None. |
| **C-09** | F-07 | Payload data patterns (`din` on accepted writes & `dout` on accepted reads) | `all_zeros (8'h00)`, `all_ones (8'hFF)`, `alt_aa (8'hAA)`, `alt_55 (8'h55)`, `walking_1`, `walking_0`, `other_random` | Exhaustive all-256 values excluded per `spec.md` §2. |
| **C-10** | F-08 | Gray pointer step Hamming distance (`$countones(g_ptr ^ $past(g_ptr))`) for `g_wptr` and `g_rptr` | `hold (0)`, `single_bit_step (1)` | `illegal_bins multi_bit_jump` (`>= 2` bits flipped out of reset). |
| **C-11** | F-09 *(stretch)* | Parameterized `DATA_WIDTH` / `ADDR_WIDTH` configs | `cfg_8x128`, `cfg_16x16 (DW=16, AW=4)`, `cfg_32x8 (DW=32, AW=3)` | `ADDR_WIDTH < 2` excluded per `spec.md` §2 (`PTR_WIDTH >= 3` RTL requirement). |
| **C-12** | F-10 *(stretch)* | Simultaneous mid-operation reset states (`occ` when `w_res==0 && r_res==0`) | `rst_at_empty (0)`, `rst_at_mid (1..127)`, `rst_at_full (128)` | Single-sided reset excluded per `spec.md` §2. |

---

## 1.5 Assertions

Every `assert property` below is paired with a `cover property` (`assert + cover`) so we verify the condition actually triggered in simulation and never passed trivially because an antecedent stayed false.

| ID | Feature | Property in plain words (with exact RTL condition) | Type | Where bound |
|---|---|---|---|---|
| **A-01** | F-01, F-09, F-10 | **Reset outputs:** Whenever `!w_res`, `full == 1'b0`; whenever `!r_res`, `empty == 1'b1 && dout == '0`. Cover proves reset was observed active and then released. | `assert + cover` | Interface / SVA bind |
| **A-02** | F-01 – F-10 | **No unknown (`X`/`Z`) outputs out of reset:** On `fw_clk` when `w_res`, `!$isunknown(full)`. On `fr_clk` when `r_res`, `!$isunknown({empty, dout})`. Cover proves both domains ran multiple active cycles out of reset. | `assert + cover` | Interface / SVA bind |
| **A-03** | F-03 | **Write pointers freeze when full:** On `fw_clk` (`disable iff (!w_res)`), if `w_en && full`, then on the next `fw_clk` edge `b_wptr` and `g_wptr` equal their previous values (`$stable(b_wptr) && $stable(g_wptr)`). Cover specifically hits `w_en && full`. | `assert + cover` | SVA bind to `async_fifo` (`n1`) |
| **A-04** | F-04 | **Read pointers & `dout` freeze when empty:** On `fr_clk` (`disable iff (!r_res)`), if `r_en && empty`, then on the next `fr_clk` edge `b_rptr`, `g_rptr`, and `dout` stay unchanged. Cover specifically hits `r_en && empty`. | `assert + cover` | SVA bind to `async_fifo` (`n2` + `dout`) |
| **A-05** | F-02, F-04 | **`dout` holds steady when no read is accepted:** On `fr_clk` (`disable iff (!r_res)`), if `!(r_en && !empty)`, `dout` on the next `fr_clk` edge equals the current `dout`. Cover hits both idle hold (`r_en==0`) and empty hold (`r_en && empty`). | `assert + cover` | Interface / SVA bind |
| **A-06** | F-08 | **Gray pointer changes at most 1 bit per cycle:** Out of reset (skipping first edge after reset release), `$onehot0(g_wptr ^ $past(g_wptr))` on `fw_clk` and `$onehot0(g_rptr ^ $past(g_rptr))` on `fr_clk`. Cover specifically hits `1`-bit changes (`$countones(...) == 1`) on both pointers. | `assert + cover` | SVA bind to `async_fifo` (`n1`, `n2`) |
| **A-07** | F-03, F-05, F-09 | **Accepted write increments `b_wptr` by 1 (mod `2*DEPTH`):** On `fw_clk` (`disable iff (!w_res)`), `w_en && !full |=> b_wptr == ($past(b_wptr) + 1'b1)`. Cover hits normal step, `8'h7F -> 8'h80`, and `8'hFF -> 8'h00` wrap. | `assert + cover` | SVA bind to `async_fifo` (`n1`) |
| **A-08** | F-04, F-05, F-09 | **Accepted read increments `b_rptr` by 1 (mod `2*DEPTH`):** On `fr_clk` (`disable iff (!r_res)`), `r_en && !empty |=> b_rptr == ($past(b_rptr) + 1'b1)`. Cover hits normal step, `8'h7F -> 8'h80`, and `8'hFF -> 8'h00` wrap. | `assert + cover` | SVA bind to `async_fifo` (`n2`) |
| **A-09** | F-06 | **Occupancy never overflows or underflows:** Out of reset (`disable iff (!w_res || !r_res)`), modulo pointer difference `(b_wptr - b_rptr)` stays within `0 .. DEPTH` (`<= 128`). Cover hits simultaneous `w_en && !full` and `r_en && !empty` at mid-level. | `assert + cover` | SVA bind to `async_fifo` |

---

## 1.6 Block Diagram

The diagram below shows both the **internal DUT blocks** (`rtl/Async_fifo_rtl.sv`) and **how the UVM testbench connects around it**:

- **Write side (`fw_clk`):** Write Agent drives `w_en`/`din` and observes `full`; `w_ptr_handler` stores writes in `mem` and sends `g_wptr` across to the read domain.
- **Read side (`fr_clk`):** Read Agent drives `r_en` and observes `empty`/`dout`; `r_ptr_handler` reads `mem` into `dout` and sends `g_rptr` back to the write domain.
- **Checking & Coverage:** Both monitors feed an independent **Scoreboard + Golden Queue** and **Coverage Collector**, while **SVA Bind** checks pin and pointer rules directly on the DUT every cycle.

```mermaid
flowchart LR
    subgraph TB["Verification Testbench (Phase 2/3)"]
        WA["Write Agent<br/>(drives w_en, din; watches full)"]
        RA["Read Agent<br/>(drives r_en; watches empty, dout)"]
        SB["Scoreboard + Golden Queue<br/>(independent FIFO model)"]
        COV["Functional Coverage<br/>(C-01 .. C-12)"]
        SVA["SVA Checker Module<br/>(A-01 .. A-09, bound to DUT)"]
    end

    subgraph DUT["DUT: async_fifo (rtl/Async_fifo_rtl.sv)"]
        subgraph WDOM["Write Domain (fw_clk, w_res)"]
            WPH["w_ptr_handler (n1)<br/>b_wptr, g_wptr, 2-FF sync_g_rptr, full"]
        end
        MEM["mem[0:127]<br/>(128 x 8 Storage Array)"]
        subgraph RDOM["Read Domain (fr_clk, r_res)"]
            RPH["r_ptr_handler (n2)<br/>b_rptr, g_rptr, 2-FF sync_g_wptr, empty"]
            DOUT["dout Register<br/>(1-cycle read latency)"]
        end
        WPH -- "b_wptr[6:0]" --> MEM
        WPH -- "g_wptr (2-FF CDC)" --> RPH
        RPH -- "g_rptr (2-FF CDC)" --> WPH
        RPH -- "b_rptr[6:0]" --> MEM
        MEM -- "mem[raddr]" --> DOUT
    end

    WA -- "fw_clk, w_res, w_en, din" --> WPH
    WA -- "din (when w_en && !full)" --> MEM
    WPH -- "full" --> WA

    RA -- "fr_clk, r_res, r_en" --> RPH
    RPH -- "empty" --> RA
    DOUT -- "dout" --> RA

    WA -- "write monitor ap" --> SB
    RA -- "read monitor ap" --> SB
    WA -- "write monitor ap" --> COV
    RA -- "read monitor ap" --> COV
    DUT -. "bound probes" .- SVA
```

---

## 1.7 Traceability Table

**Phase 1 pass rule check:** Every feature (`F-01` – `F-10`) maps to at least one waveform, coverpoint, assertion, checker, and planned test. All statuses stay `not done` until implemented and run in Phase 3.

| Feature | Waveform | Coverpoint | Assertion | Checker | Test | Status |
|---|---|---|---|---|---|---|
| **F-01** Reset & initial state | `W-01` | `C-01` | `A-01`, `A-02` | SVA + Scoreboard | `fifo_reset_test` | `not done` |
| **F-02** Basic R/W & registered `dout` | `W-02` | `C-02`, `C-03`, `C-05` | `A-02`, `A-05` | Scoreboard + SVA | `fifo_smoke_rw_test` | `not done` |
| **F-03** Full & overflow protection | `W-03` | `C-02`, `C-05`, `C-06` | `A-03`, `A-07` | Scoreboard + SVA | `fifo_full_overflow_test` | `not done` |
| **F-04** Empty & underflow protection | `W-04` | `C-03`, `C-05`, `C-06` | `A-04`, `A-05`, `A-08` | Scoreboard + SVA | `fifo_empty_underflow_test` | `not done` |
| **F-05** Pointer wrap-around (`128` & `256`) | `W-05` | `C-07` | `A-06`, `A-07`, `A-08` | Scoreboard + SVA | `fifo_wraparound_test` | `not done` |
| **F-06** Simultaneous R/W & clock ratios | `W-06` | `C-04`, `C-08` | `A-09` | Scoreboard + SVA | `fifo_async_clocks_test` | `not done` |
| **F-07** Data corner patterns | `W-02` | `C-09` | `A-02` | Scoreboard | `fifo_data_patterns_test` | `not done` |
| **F-08** Gray-code 1-bit CDC invariant | `W-02`, `W-03`, `W-05` | `C-10` | `A-06` | SVA | `fifo_random_stress_test` | `not done` |
| **F-09** Parameter sweeps *(stretch)* | `W-07` | `C-11` | `A-01`, `A-02`, `A-07`, `A-08` | Scoreboard + SVA | `fifo_param_sweep_test` | `not done` |
| **F-10** Simultaneous mid-op reset *(stretch)* | `W-08` | `C-12` | `A-01`, `A-02` | Scoreboard + SVA | `fifo_mid_reset_test` | `not done` |
