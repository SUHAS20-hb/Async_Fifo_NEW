# Async FIFO Verification Plan (Phase 1)

**Status:** Updated to include hardware `overflow` / `underflow` flags and showcase SVA suite (`A-01`–`A-17`).  
**Source of Truth:** [docs/spec.md](spec.md) | **DUT:** [rtl/Async_fifo_rtl.sv](../rtl/Async_fifo_rtl.sv) (`async_fifo`)

---

## How to Read This Verification Plan (Plain Overview)

A **Verification Plan (V-plan)** connects every requirement in [spec.md](spec.md) to concrete tests and checks:

1. **Features (`F-01` – `F-10`):** What the FIFO must do (must-have core rules vs. optional stretch goals).
2. **Signals (§1.2):** Every pin in the write (`fw_clk`) and read (`fr_clk`) domains, including `overflow` and `underflow`.
3. **Waveforms (`W-01` – `W-08`):** Exact cycle-by-cycle timing diagrams in `docs/waves/`.
4. **Coverpoints (`C-01` – `C-14`):** Functional coverage bins proving every condition and error pulse actually occurred.
5. **Assertions (`A-01` – `A-17`):** Always-on SVA rules checked every clock edge, each paired with a `cover` property so none pass vacuously.
6. **Traceability (§1.7):** End-to-end mapping from every feature to waveform, coverpoint, assertion, checker, and test.

---

## 1.1 Features

| ID | Feature | Spec Reference | Priority | Plain Takeaway & Technical Rule |
|---|---|---|---|---|
| **F-01** | Reset & Initial State | `spec.md` §3, §4.2 | `must` | Asserting `w_res=0` and `r_res=0` clears `mem`, pointers, `dout=0`, `overflow=0`, `underflow=0`, forces `full=0` and `empty=1`, and stays X-free after release. |
| **F-02** | Single & Burst Write/Read Ordering with Registered `dout` | `spec.md` §1, §3, §4.3 | `must` | Accepted writes (`w_en && !full`) drain in exact FIFO order on accepted reads (`r_en && !empty`), with `dout` valid on the `fr_clk` edge immediately after acceptance. |
| **F-03** | Full Flag, Overflow Blocking & `overflow` Error Pulse | `spec.md` §1, §3, §4.3 | `must` | Filling `DEPTH = 128` asserts `full=1`; extra writes with `w_en=1` while `full=1` freeze pointers & `mem` (zero overwrite) and assert `overflow=1` for 1 `fw_clk` cycle. |
| **F-04** | Empty Flag, Underflow Blocking & `underflow` Error Pulse | `spec.md` §1, §3, §4.3 | `must` | Draining all entries asserts `empty=1`; extra reads with `r_en=1` while `empty=1` freeze pointers & `dout` and assert `underflow=1` for 1 `fr_clk` cycle. |
| **F-05** | Pointer Wrap-Around (`DEPTH` & `2*DEPTH` Boundaries) | `spec.md` §1, §3 | `must` | Streaming past `128` (`8'h7F -> 8'h80`) and `256` (`8'hFF -> 8'h00`) wraps smoothly across the MSB phase bit without aliasing or false `full`/`empty`. |
| **F-06** | Simultaneous Read/Write Across Asymmetric Clock Ratios | `spec.md` §2.1, §3, §4.3 | `must` | Concurrent writes and reads under fast-W/slow-R, ~equal skewed, and slow-W/fast-R preserve exact data order; 2-FF sync lag clears flags within 4 cycles once non-full/non-empty. |
| **F-07** | Data Integrity Across Corner & Random Bit Patterns | `spec.md` §3 | `must` | `8'h00`, `8'hFF`, `8'hAA`, `8'h55`, walking-1/0, and random payloads pass bit-for-bit intact (`mem` to `dout`). |
| **F-08** | Gray-Code & CDC Structural Invariants | `spec.md` §1, §2.2, §3 | `must` | `g_wptr` and `g_rptr` change at most 1 bit per clock, always match `(b_ptr >> 1) ^ b_ptr`, and never lose `full`/`empty` guards when `occ==DEPTH` or `occ==0`. |
| **F-09** | Parameterized Width & Depth Scaling | `spec.md` §2.1, §3, §4.1 | `stretch` | Non-default `DATA_WIDTH` (`16`, `32`) and `ADDR_WIDTH` (`3`, `4`, `5`; always `>= 2`) scale depth and data width properly. |
| **F-10** | Simultaneous Mid-Operation Reset Recovery | `spec.md` §3 | `stretch` | Asserting `w_res=0` and `r_res=0` together mid-traffic cleanly clears `mem`, flags (`full=0`, `empty=1`, `overflow=0`, `underflow=0`), and `dout=0`. |

---

## 1.2 Signals

### Interface 1: Write Domain (`fw_clk`, `w_res`)

| Signal | Direction (DUT view) | Width | Meaning | Reset value (`w_res = 0`) |
|---|---|---|---|---|
| `fw_clk` | `input` | `1` | Write clock (`posedge fw_clk`). | — |
| `w_res` | `input` | `1` | Active-low async write reset (`0` clears `b_wptr`, `g_wptr`, sync FFs, `full`, `overflow`, and `mem`). | — |
| `w_en` | `input` | `1` | Write enable; writes `din` and advances pointer iff `w_en && !full`. | — |
| `din` | `input` | `DATA_WIDTH` (`8`) | Write payload presented on `fw_clk`. | — |
| `full` | `output` | `1` | Registered full flag (`1` = full, writes blocked). | `1'b0` |
| `overflow` | `output reg` | `1` | Registered 1-cycle error pulse asserted on cycle after `w_en && full`. | `1'b0` |

### Interface 2: Read Domain (`fr_clk`, `r_res`)

| Signal | Direction (DUT view) | Width | Meaning | Reset value (`r_res = 0`) |
|---|---|---|---|---|
| `fr_clk` | `input` | `1` | Read clock (`posedge fr_clk`). | — |
| `r_res` | `input` | `1` | Active-low async read reset (`0` clears `b_rptr`, `g_rptr`, sync FFs, `empty`, `underflow`, `dout`). | — |
| `r_en` | `input` | `1` | Read enable; latches `dout` and advances pointer iff `r_en && !empty`. | — |
| `empty` | `output` | `1` | Registered empty flag (`1` = empty, reads blocked). | `1'b1` |
| `underflow` | `output reg` | `1` | Registered 1-cycle error pulse asserted on cycle after `r_en && empty`. | `1'b0` |
| `dout` | `output reg` | `DATA_WIDTH` (`8`) | Registered read payload; updates after `posedge fr_clk` when `r_en && !empty`, holds otherwise. | `{DATA_WIDTH{1'b0}}` |

---

## 1.3 Waveforms

| ID | Scenario | What the waveform must show | Image file | Spec reference |
|---|---|---|---|---|
| **W-01** | Startup Async Reset & Idle Stability | `w_res=0, r_res=0` force `full=0`, `overflow=0`, `empty=1`, `underflow=0`, `dout=8'h00`; X-free after release. | [W-01.svg](waves/W-01.svg) | `spec.md` §3, §4.2 |
| **W-02** | Single Write, 2-FF CDC Sync Lag, and Registered Read | `w_en=1, din=8'hA5` advances `g_wptr`; `empty` drops after ~2–3 `fr_clk` cycles; `r_en=1` at cycle $k$ puts `8'hA5` on `dout` at cycle $k+1$. | [W-02.svg](waves/W-02.svg) | `spec.md` §1, §4.3 |
| **W-03** | Fill to Full, Overflow Blocking & `overflow` Pulse | 128th write sets `full=1`; extra `w_en=1` writes freeze `b_wptr`/`mem[127]` and drive 1-cycle `overflow=1` on the next `fw_clk` edge. | [W-03.svg](waves/W-03.svg) | `spec.md` §3, §4.3 |
| **W-04** | Drain to Empty, Underflow Blocking & `underflow` Pulse | Last read sets `empty=1` and latches `D_LAST`; extra `r_en=1` reads freeze `b_rptr`/`dout` and drive 1-cycle `underflow=1` on the next `fr_clk` edge. | [W-04.svg](waves/W-04.svg) | `spec.md` §3, §4.3 |
| **W-05** | Pointer Wrap-Around (`DEPTH` & `2*DEPTH`) | Streaming > 256 bytes crosses `8'h7F->8'h80` (`g_ptr: 8'h40->8'hC0`) and `8'hFF->8'h00` (`g_ptr: 8'h80->8'h00`) with 1-bit Gray steps. | [W-05.svg](waves/W-05.svg) | `spec.md` §1, §3 |
| **W-06** | Simultaneous R/W Across Asymmetric Clocks | Fast `fw_clk` vs. slow `fr_clk`: conservative ~2–3 cycle `full` lag, `0 <= occ <= 128` invariant, bounded CDC release. | [W-06.svg](waves/W-06.svg) | `spec.md` §2.1, §4.3 |
| **W-07** | Parameterized Width/Depth Variant *(stretch)* | `DATA_WIDTH=16, ADDR_WIDTH=3 (DEPTH=8)` asserts `full=1` at 8 entries and transfers 16-bit payloads cleanly. | [W-07.svg](waves/W-07.svg) | `spec.md` §3, §4.1 |
| **W-08** | Simultaneous Mid-Operation Reset Recovery *(stretch)* | `w_res=0, r_res=0` asserted together mid-stream immediately clear flags/FIFO so post-reset reads return only fresh data. | [W-08.svg](waves/W-08.svg) | `spec.md` §3 |

---

## 1.4 Coverpoints

| ID | Feature | Coverpoint or cross | Bins | Illegal or ignore bins (with reason) |
|---|---|---|---|---|
| **C-01** | F-01 | Reset polarity & post-reset flags (`{w_res, r_res}` × `{full, empty}`) | `in_reset: {rst=1, full=0, empty=1}`; `released: {rst=0, full=0/1, empty=0/1}` | `ignore_bins`: `in_reset && full==1` and `in_reset && empty==0` (impossible under reset). |
| **C-02** | F-02, F-03 | Write handshake on `fw_clk` (`w_en` × `full`) | `(0,0)`, `(1,0)` accepted write, `(0,1)`, `(1,1)` overflow attempt | None. |
| **C-03** | F-02, F-04 | Read handshake on `fr_clk` (`r_en` × `empty`) | `(0,0)`, `(1,0)` accepted read, `(0,1)`, `(1,1)` underflow attempt | None. |
| **C-04** | F-02, F-06 | Simultaneous active R/W overlap (`w_en && !full` concurrent with `r_en && !empty`) | `sim_rw_near_empty`, `sim_rw_mid`, `sim_rw_near_full` | Excludes cross-clock `{full==1, empty==1}` skew as illegal. |
| **C-05** | F-02, F-03, F-04 | Scoreboard true occupancy level (`occ`) | `occ_empty (0)`, `occ_low`, `occ_mid`, `occ_high`, `occ_full (DEPTH)` | Out-of-bounds checked by scoreboard & `A-09`. |
| **C-06** | F-03, F-04 | Flag transitions (`full` and `empty`) | `full (0=>1, 1=>0)`, `empty (1=>0, 0=>1)` | None. |
| **C-07** | F-05 | Pointer wrap-around transitions (`b_wptr`, `b_rptr`) | `half_wrap ((DEPTH-1)=>DEPTH)`, `full_wrap ((2*DEPTH-1)=>0)` | None. |
| **C-08** | F-06 | Clock frequency ratio regimes | `fast_w_slow_r`, `near_equal_shifted`, `slow_w_fast_r` | None. |
| **C-09** | F-07 | Payload corner patterns (`din` & `dout`) | `all_zeros`, `all_ones`, `alt_aa`, `alt_55`, `walking_1`, `walking_0`, `random` | Exhaustive $2^{\text{DATA\_WIDTH}}$ excluded per `spec.md` §3. |
| **C-10** | F-08 | Gray pointer step Hamming distance (`g_wptr`, `g_rptr`) | `hold (0)`, `step_1 (1)` | `illegal_bins multi_bit_jump` (`>= 2` bits out of reset). |
| **C-11** | F-09 *(stretch)* | Parameterized `DATA_WIDTH` / `ADDR_WIDTH` configs | `cfg_8x128`, `cfg_16x16`, `cfg_32x8` | `ADDR_WIDTH < 2` excluded (`PTR_WIDTH >= 3` RTL constraint). |
| **C-12** | F-10 *(stretch)* | Simultaneous mid-op reset states (`occ` at reset) | `rst_at_empty (0)`, `rst_at_mid (1..DEPTH-1)`, `rst_at_full (DEPTH)` | Single-sided reset excluded per `spec.md` §3. |
| **C-13** | F-03 | Hardware `overflow` error flag & pulse (`fw_clk`) | `low (0)`, `high (1)`, `pulse (0=>1=>0)` | None. |
| **C-14** | F-04 | Hardware `underflow` error flag & pulse (`fr_clk`) | `low (0)`, `high (1)`, `pulse (0=>1=>0)` | None. |

---

## 1.5 Assertions

Every assertion (`assert property`) is paired with a `cover property` (`assert + cover`) in `tb/fifo_sva.sv` to prove non-vacuous execution.

| ID | Feature | Property in plain words (with exact RTL rule) | Type | Where bound |
|---|---|---|---|---|
| **A-01** | F-01, F-09, F-10 | **Reset outputs:** `!w_res` forces `full==0 && overflow==0`; `!r_res` forces `empty==1 && underflow==0 && dout==0`. | `assert + cover` | SVA bind (`async_fifo`) |
| **A-02** | F-01 – F-10 | **No `X`/`Z` outputs out of reset:** `!$isunknown({full, overflow})` on `fw_clk`; `!$isunknown({empty, underflow, dout})` on `fr_clk`. | `assert + cover` | SVA bind (`async_fifo`) |
| **A-03** | F-03 | **Write pointers freeze on full:** `(w_en && full) |=> ($stable(b_wptr) && $stable(g_wptr))` on `fw_clk`. | `assert + cover` | SVA bind (`async_fifo`) |
| **A-04** | F-04 | **Read pointers & `dout` freeze on empty:** `(r_en && empty) |=> ($stable(b_rptr) && $stable(g_rptr) && $stable(dout))` on `fr_clk`. | `assert + cover` | SVA bind (`async_fifo`) |
| **A-05** | F-02, F-04 | **`dout` holds steady when no read accepted:** `!(r_en && !empty) |=> $stable(dout)` on `fr_clk`. | `assert + cover` | SVA bind (`async_fifo`) |
| **A-06** | F-08 | **Gray pointer 1-bit step:** `$onehot0(g_wptr ^ $past(g_wptr))` on `fw_clk`; `$onehot0(g_rptr ^ $past(g_rptr))` on `fr_clk`. | `assert + cover` | SVA bind (`async_fifo`) |
| **A-07** | F-03, F-05, F-09 | **Accepted write increments `b_wptr` by 1:** `(w_en && !full) |=> b_wptr == ($past(b_wptr) + 1)` + wrap covers. | `assert + cover` | SVA bind (`async_fifo`) |
| **A-08** | F-04, F-05, F-09 | **Accepted read increments `b_rptr` by 1:** `(r_en && !empty) |=> b_rptr == ($past(b_rptr) + 1)` + wrap covers. | `assert + cover` | SVA bind (`async_fifo`) |
| **A-09** | F-06 | **Occupancy bounds `[0, DEPTH]`:** `occ_diff = (b_wptr - b_rptr) <= DEPTH` on both clocks; covers concurrent mid R/W. | `assert + cover` | SVA bind (`async_fifo`) |
| **A-10** | F-03 | **Overflow memory protection:** `(w_en && full) |=> $stable(w_mem_slot)` proves `mem[b_wptr]` is never overwritten. | `assert + cover` | SVA bind (`async_fifo`) |
| **A-11** | F-03, F-08 | **No-missed-full (overflow guard):** `(occ_diff == DEPTH) |-> (full === 1'b1)` on both `fw_clk` and `fr_clk`. | `assert + cover` | SVA bind (`async_fifo`) |
| **A-12** | F-04, F-08 | **No-missed-empty (underflow guard):** `(occ_diff == 0) |-> (empty === 1'b1)` on both `fw_clk` and `fr_clk`. | `assert + cover` | SVA bind (`async_fifo`) |
| **A-13** | F-02, F-07 | **Memory-to-`dout` read integrity:** `(r_en && !empty) |=> (dout === $past(r_mem_slot))` on `fr_clk`. | `assert + cover` | SVA bind (`async_fifo`) |
| **A-14** | F-08 | **Binary-to-Gray encoder consistency:** `g_wptr === ((b_wptr >> 1) ^ b_wptr)` and `g_rptr === ((b_rptr >> 1) ^ b_rptr)`. | `assert + cover` | SVA bind (`async_fifo`) |
| **A-15** | F-06 | **Bounded CDC flag liveness:** `(full && (occ_diff < DEPTH))[*4] |=> !full` (`fw_clk`) and `(empty && (occ_diff > 0))[*4] |=> !empty` (`fr_clk`). | `assert + cover` | SVA bind (`async_fifo`) |
| **A-16** | F-03 | **Hardware `overflow` pulse accuracy:** `(w_en && full) |=> overflow` and `!(w_en && full) |=> !overflow` + `0->1->0` cover. | `assert + cover` | SVA bind (`async_fifo`) |
| **A-17** | F-04 | **Hardware `underflow` pulse accuracy:** `(r_en && empty) |=> underflow` and `!(r_en && empty) |=> !underflow` + `0->1->0` cover. | `assert + cover` | SVA bind (`async_fifo`) |

---

## 1.6 Block Diagram

```mermaid
flowchart LR
    subgraph TB["Verification Testbench"]
        WA["Write Agent<br/>(drives w_en, din; watches full, overflow)"]
        RA["Read Agent<br/>(drives r_en; watches empty, underflow, dout)"]
        SB["Scoreboard + Golden Queue<br/>(checks data + overflow/underflow pulses)"]
        COV["Functional Coverage<br/>(C-01 .. C-14)"]
        SVA["SVA Checker Module<br/>(A-01 .. A-17, bound to DUT)"]
    end

    subgraph DUT["DUT: async_fifo (rtl/Async_fifo_rtl.sv)"]
        subgraph WDOM["Write Domain (fw_clk, w_res)"]
            WPH["w_ptr_handler (n1)<br/>b_wptr, g_wptr, 2-FF sync_g_rptr, full"]
            OVF["overflow reg<br/>(w_en &amp;&amp; full)"]
        end
        MEM["mem[0:127]<br/>(128 x 8 Storage Array)"]
        subgraph RDOM["Read Domain (fr_clk, r_res)"]
            RPH["r_ptr_handler (n2)<br/>b_rptr, g_rptr, 2-FF sync_g_wptr, empty"]
            UDF["underflow reg<br/>(r_en &amp;&amp; empty)"]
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
    OVF -- "overflow" --> WA

    RA -- "fr_clk, r_res, r_en" --> RPH
    RPH -- "empty" --> RA
    UDF -- "underflow" --> RA
    DOUT -- "dout" --> RA

    WA -- "write monitor ap" --> SB
    RA -- "read monitor ap" --> SB
    WA -- "write monitor ap" --> COV
    RA -- "read monitor ap" --> COV
    DUT -. "bound probes" .- SVA
```

---

## 1.7 Traceability Table

| Feature | Waveform | Coverpoint | Assertion | Checker | Test | Status |
|---|---|---|---|---|---|---|
| **F-01** Reset & initial state | `W-01` | `C-01` | `A-01`, `A-02` | SVA + Scoreboard | `fifo_reset_test` | `not done` |
| **F-02** Basic R/W & registered `dout` | `W-02` | `C-02`, `C-03`, `C-05` | `A-02`, `A-05`, `A-13` | Scoreboard + SVA | `fifo_smoke_rw_test` | `not done` |
| **F-03** Full, overflow protection & `overflow` pulse | `W-03` | `C-02`, `C-05`, `C-06`, `C-13` | `A-03`, `A-07`, `A-10`, `A-11`, `A-16` | Scoreboard + SVA | `fifo_full_overflow_test` | `not done` |
| **F-04** Empty, underflow protection & `underflow` pulse | `W-04` | `C-03`, `C-05`, `C-06`, `C-14` | `A-04`, `A-05`, `A-08`, `A-12`, `A-17` | Scoreboard + SVA | `fifo_empty_underflow_test` | `not done` |
| **F-05** Pointer wrap-around (`128` & `256`) | `W-05` | `C-07` | `A-06`, `A-07`, `A-08`, `A-14` | Scoreboard + SVA | `fifo_wraparound_test` | `not done` |
| **F-06** Simultaneous R/W & clock ratios | `W-06` | `C-04`, `C-08` | `A-09`, `A-15` | Scoreboard + SVA | `fifo_async_clocks_test` | `not done` |
| **F-07** Data corner patterns | `W-02` | `C-09` | `A-02`, `A-13` | Scoreboard + SVA | `fifo_data_patterns_test` | `not done` |
| **F-08** Gray-code & CDC structural invariants | `W-02`, `W-03`, `W-05` | `C-10` | `A-06`, `A-11`, `A-12`, `A-14` | SVA | `fifo_random_stress_test` | `not done` |
| **F-09** Parameter sweeps *(stretch)* | `W-07` | `C-11` | `A-01`, `A-02`, `A-07`, `A-08`, `A-16`, `A-17` | Scoreboard + SVA | `fifo_param_sweep_test` | `not done` |
| **F-10** Simultaneous mid-op reset *(stretch)* | `W-08` | `C-12` | `A-01`, `A-02` | Scoreboard + SVA | `fifo_mid_reset_test` | `not done` |
