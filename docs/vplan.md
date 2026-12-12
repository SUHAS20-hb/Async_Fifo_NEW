# Async FIFO Verification Plan (Phase 1 — Gate G1)

**Mode:** `VERIFY` | **Baseline Tag:** `rtl-freeze-v1` | **Gate:** `G1` (**APPROVED via `Approve G1`**)  
**Parent Specs:** [spec.md](file:///c:/Users/Hp/Documents/Async_Fifo/docs/spec.md), [arch_spec.md](file:///c:/Users/Hp/Documents/Async_Fifo/docs/arch_spec.md), [uarch_spec.md](file:///c:/Users/Hp/Documents/Async_Fifo/docs/uarch_spec.md)  
**Date:** 2026-12-12

---

## 1.1 Features (`F-01` .. `F-10`)

| ID | Feature | Spec reference | Priority |
|---|---|---|---|
| `F-01` | Asynchronous active-low reset initialization & release (`w_res=0, r_res=0` -> `full=0, empty=1, overflow=0, underflow=0, dout=0`) | `spec.md` §1, §3.2; `arch_spec.md` §2.1 Req 6 | `must` |
| `F-02` | Basic FIFO ordering, 1-cycle registered `dout` read latency (`r_en && !empty`), and idle `dout` hold | `spec.md` §3.2; `arch_spec.md` §2.1 Req 1, 3 | `must` |
| `F-03` | Full backpressure at `DEPTH=128` (`full=1`), blocking writes and asserting 1-cycle `overflow` on `w_en && full` without memory/pointer corruption | `spec.md` §2; `arch_spec.md` §2.1 Req 4–5 | `must` |
| `F-04` | Empty backpressure (`empty=1`), blocking reads and asserting 1-cycle `underflow` on `r_en && empty` without `dout`/pointer corruption | `spec.md` §2; `arch_spec.md` §2.1 Req 4–5 | `must` |
| `F-05` | Simultaneous write & read across empty, mid-occupancy, and full states without data loss or `full && empty` collision | `spec.md` §1; `arch_spec.md` §2.1 Req 1; `uarch_spec.md` §4 | `must` |
| `F-06` | Binary & Gray pointer wrap-around across lap boundaries (`127 -> 0` and `255 -> 0`, `> 256` transfers) with 1-bit Gray steps | `spec.md` §1; `uarch_spec.md` §3.2, `CC-04` | `must` |
| `F-07` | Asynchronous clock frequency & phase variations (fast wr/slow rd, slow wr/fast rd, equal-freq phase offset; conservative 2-FF CDC lag) | `spec.md` §1, §3.1; `arch_spec.md` §3.1, §3.4 | `must` |
| `F-08` | Full data-integrity patterns across `din`/`dout` (`8'h00`, `8'hFF`, `8'hAA`, `8'h55`, walking-1, constrained random) | `spec.md` §2 (`Coverage goals`) | `must` |
| `F-09` | Parameterized geometry builds (`DATA_WIDTH=16`/`32`, `ADDR_WIDTH=4` -> `DEPTH=16`) | `spec.md` §1, §2; `arch_spec.md` §3.2 | `stretch` |
| `F-10` | Simultaneous mid-operation reset recovery (`w_res=0 && r_res=0` while non-empty) followed by clean post-reset streaming | `spec.md` §1, §2 (`Reset`) | `stretch` |

---

## 1.2 Signal Contracts (Per Interface, DUT View)

### Write Interface (`fifo_wr_if` — Clock `fw_clk`, Reset `w_res`)

| Signal | Dir (DUT view) | Width | Meaning | Reset value |
|---|---|---|---|---|
| `fw_clk` | `input` | `1` | Write-domain clock (rising edge active) | N/A |
| `w_res` | `input` | `1` | Active-low asynchronous write reset | N/A (`0` asserts) |
| `w_en` | `input` | `1` | Write enable request (`w_en && !full` stores `din`) | N/A (TB drives `0`) |
| `din` | `input` | `DATA_WIDTH` (`8`) | Write payload data | N/A (TB drives `0`) |
| `full` | `output` | `1` | Full flag (`1` blocks write storage at `DEPTH`) | `1'b0` |
| `overflow` | `output` | `1` | 1-cycle registered error pulse after `w_en && full` | `1'b0` |

### Read Interface (`fifo_rd_if` — Clock `fr_clk`, Reset `r_res`)

| Signal | Dir (DUT view) | Width | Meaning | Reset value |
|---|---|---|---|---|
| `fr_clk` | `input` | `1` | Read-domain clock (rising edge active) | N/A |
| `r_res` | `input` | `1` | Active-low asynchronous read reset | N/A (`0` asserts) |
| `r_en` | `input` | `1` | Read enable request (`r_en && !empty` pops to `dout`) | N/A (TB drives `0`) |
| `empty` | `output` | `1` | Empty flag (`1` blocks read pop when 0 entries visible) | `1'b1` |
| `underflow` | `output` | `1` | 1-cycle registered error pulse after `r_en && empty` | `1'b0` |
| `dout` | `output` | `DATA_WIDTH` (`8`) | Registered read data (`1` `fr_clk` latency; holds otherwise) | `{DATA_WIDTH{1'b0}}` |

---

## 1.3 Planned Reference Waveforms (`docs/waves/`)

| ID | Scenario | What the waveform must show | Image file in `docs/waves` | Spec reference |
|---|---|---|---|---|
| `W-01` | Reset assertion & release | Both `w_res=0` & `r_res=0` for `>=5` slow cycles forcing `full=0, empty=1, overflow=0, underflow=0, dout=00` and clean idle hold after release | [W-01_reset.svg](file:///c:/Users/Hp/Documents/Async_Fifo/docs/waves/W-01_reset.svg) | `spec.md` §3.2 |
| `W-02` | Single write & read (`dout` latency/hold) | `w_en=1, din=A5` accepted; `empty` drops after 2-FF `u_sync_w2r` + flag stage; `r_en=1` updates `dout=A5` 1 cycle later and holds while idle | [W-02_single_rw.svg](file:///c:/Users/Hp/Documents/Async_Fifo/docs/waves/W-02_single_rw.svg) | `spec.md` §3.2 |
| `W-03` | Fill-to-full & overflow pulse | 128th write raises `full=1`; extra `w_en=1` triggers 1-cycle `overflow=1` per blocked write without altering stored words | [W-03_full_overflow.svg](file:///c:/Users/Hp/Documents/Async_Fifo/docs/waves/W-03_full_overflow.svg) | `arch_spec.md` §2.1 Req 4–5 |
| `W-04` | Drain-to-empty & underflow pulse | Draining last word raises `empty=1`; `r_en=1` while empty pulses `underflow=1` for 1 `fr_clk` cycle while `dout` holds prior value | [W-04_empty_underflow.svg](file:///c:/Users/Hp/Documents/Async_Fifo/docs/waves/W-04_empty_underflow.svg) | `arch_spec.md` §2.1 Req 4–5 |
| `W-05` | Simultaneous R/W mid-occupancy | Overlapping `w_en=1` and `r_en=1` with `!full && !empty` showing continuous streaming with `overflow=0, underflow=0` | [W-05_sim_rw.svg](file:///c:/Users/Hp/Documents/Async_Fifo/docs/waves/W-05_sim_rw.svg) | `uarch_spec.md` §4 |
| `W-06` | Pointer MSB wrap-around | Binary pointer crossing `7F->80` and `FF->00` while Gray pointer (`41->40->C0->C1` / `81->80->00->01`) toggles 1 bit per step | [W-06_wraparound.svg](file:///c:/Users/Hp/Documents/Async_Fifo/docs/waves/W-06_wraparound.svg) | `uarch_spec.md` §3.2 |
| `W-07` | Asymmetric async clocks | Fast `fw_clk` vs. `2x` slower `fr_clk` demonstrating multi-edge CDC `empty` release and lossless read draining | [W-07_async_clocks.svg](file:///c:/Users/Hp/Documents/Async_Fifo/docs/waves/W-07_async_clocks.svg) | `arch_spec.md` §3.1, §3.4 |
| `W-08` | Mid-operation reset (`stretch`) | Simultaneous `w_res=0, r_res=0` mid-burst resetting `full=0, empty=1, dout=00`, followed by valid new transfers | [W-08_mid_reset.svg](file:///c:/Users/Hp/Documents/Async_Fifo/docs/waves/W-08_mid_reset.svg) | `spec.md` §2 |

---

## 1.4 Functional Coverpoints (`C-01` .. `C-10`)

All covergroups set `option.per_instance = 1;` in `tb/fifo_coverage.sv`.

| ID | Feature | Coverpoint or cross | Bins | Illegal or ignore bins (with reason) |
|---|---|---|---|---|
| `C-01` | `F-01` | `cp_reset_state` | `rst_low (0)`, `rst_high (1)`, `rst_release (0=>1)` on startup reset | `ignore_bins` single-domain reset (`w_res != r_res`) — explicitly out of scope (`spec.md` §1) |
| `C-02` | `F-02`, `F-03` | `cx_wr_en_x_full` (`cp_w_en` x `cp_full`) | `w_en={0,1}` x `full={0,1}` (`4` bins, incl. `w_en=1 & full=1` overflow stimulus) | None (`(1,1)` is required fault test target) |
| `C-03` | `F-03` | `cp_overflow_pulse` | `ovf_zero (0)`, `ovf_one (1)`, `ovf_pulse (0=>1=>0)` | None |
| `C-04` | `F-02`, `F-04` | `cx_rd_en_x_empty` (`cp_r_en` x `cp_empty`) | `r_en={0,1}` x `empty={0,1}` (`4` bins, incl. `r_en=1 & empty=1` underflow stimulus) | None (`(1,1)` is required fault test target) |
| `C-05` | `F-04` | `cp_underflow_pulse` | `udf_zero (0)`, `udf_one (1)`, `udf_pulse (0=>1=>0)` | None |
| `C-06` | `F-05`, `F-06` | `cp_occ_zone` & `cx_occ_x_sim_rw` | Model occupancy: `empty(0)`, `low(1..31)`, `mid(32..95)`, `high(96..127)`, `full(128)`, plus `wrap_laps (>=256 total wr)` | `ignore_bins empty_sim` on `(occ==0 && sim_rw)` and `full_sim` on `(occ==128 && sim_rw)` if `r_en`/`w_en` triggers fault rather than dual-accept (or separate legal simultaneous vs fault bins) |
| `C-07` | `F-02`, `F-08` | `cp_wr_data_pat`, `cp_rd_data_pat` | `all_zeros (8'h00)`, `all_ones (8'hFF)`, `alt_aa (8'hAA)`, `alt_55 (8'h55)`, `walk_one (1<<k)`, `mid_rand (4 range bins)` | None (applies equally to `din` and `dout`) |
| `C-08` | `F-02`, `F-05` | `cp_wr_delay`, `cp_rd_delay` | `back_to_back (0)`, `short_gap (1..2)`, `long_gap (3..8)` | None (`xtn_delay` knob exercised in drivers) |
| `C-09` | `F-07` | `cp_clk_regime` | `fast_wr_slow_rd`, `slow_wr_fast_rd`, `equal_phase_skew` | `ignore_bins gated_clk` — stopped clocks are out of scope (`arch_spec.md` §4) |
| `C-10` | `F-09`, `F-10` | `cp_param_geom`, `cp_mid_rst` *(stretch)* | `geom_8x128`, `geom_16x16`, `geom_32x16`; `mid_rst_when_nonempty` | Excluded from Minimum G4 gate percentage if stretch is deferred; never shrunk silently |

---

## 1.5 SVA Assertions (`A-01` .. `A-12`, Every `assert` Paired With `cover`)

| ID | Feature | Property in words | `assert` and paired `cover` | Where bound |
|---|---|---|---|---|
| `A-01` | `F-01` | While `!w_res`, `full == 0` and `overflow == 0` | `a_w_rst_vals` / `c_w_rst_vals` | `fifo_wr_if.sv` |
| `A-02` | `F-01` | While `!r_res`, `empty == 1`, `underflow == 0`, and `dout == 0` | `a_r_rst_vals` / `c_r_rst_vals` | `fifo_rd_if.sv` |
| `A-03` | `F-01`, `F-02` | When reset is inactive (`w_res`/`r_res == 1`), outputs `full`, `overflow`, `empty`, `underflow`, and `dout` contain no `X/Z` | `a_wr_no_xz`, `a_rd_no_xz` / `c_wr_no_xz`, `c_rd_no_xz` | `fifo_wr_if.sv`, `fifo_rd_if.sv` |
| `A-04` | `F-03` | Whenever `w_res && w_en && full` at `posedge fw_clk`, `overflow` asserts `1` on the next `fw_clk` cycle (unless async `!w_res`) | `a_ovf_assert` / `c_ovf_assert` | `fifo_wr_if.sv` |
| `A-05` | `F-03` | Whenever `w_res && !(w_en && full)`, `overflow` is `0` on the next `fw_clk` cycle (strict 1-cycle pulse behavior) | `a_ovf_clear` / `c_ovf_clear` | `fifo_wr_if.sv` |
| `A-06` | `F-04` | Whenever `r_res && r_en && empty` at `posedge fr_clk`, `underflow` asserts `1` on the next `fr_clk` cycle (unless async `!r_res`) | `a_udf_assert` / `c_udf_assert` | `fifo_rd_if.sv` |
| `A-07` | `F-04` | Whenever `r_res && !(r_en && empty)`, `underflow` is `0` on the next `fr_clk` cycle (strict 1-cycle pulse behavior) | `a_udf_clear` / `c_udf_clear` | `fifo_rd_if.sv` |
| `A-08` | `F-02`, `F-04` | When `r_res && (!r_en || empty)` holds on `posedge fr_clk`, `dout` remains equal to its prior-cycle value | `a_dout_hold` / `c_dout_hold` | `fifo_rd_if.sv` |
| `A-09` | `F-02`, `F-03` | Accepted write (`w_en && !full`) and backpressure (`w_en && full`) inputs are valid 2-state values after reset | `a_w_inputs_known` / `c_w_accept_seen` | `fifo_wr_if.sv` |
| `A-10` | `F-05` | When both resets are released (`w_res && r_res`), `!(full && empty)` holds on both clocks | `a_no_full_and_empty` / `c_sim_rw_mid` | `fifo_sva.sv` (`bind` to `async_fifo`) |
| `A-11` | `F-06`, `F-07` | Advancing write/read Gray pointers (`fw_g_wptr`, `fr_g_rptr`) change at most 1 bit per step (`$onehot0(curr ^ past)`) | `a_gray_wr_1bit`, `a_gray_rd_1bit` / `c_gray_wr_wrap`, `c_gray_rd_wrap` | `fifo_sva.sv` (`bind` to `async_fifo`) |
| `A-12` | `F-07` | After a write into an empty FIFO (`!empty` witness) or read from a full FIFO (`!full` witness), CDC synchronizer releases destination flag | `a_cdc_empty_release`, `a_cdc_full_release` / `c_cdc_empty_release`, `c_cdc_full_release` | `fifo_sva.sv` (`bind` to `async_fifo`) |

*(Note: Hosting `A-10`..`A-12` in `tb/fifo_sva.sv` via SV `bind async_fifo fifo_sva ...` keeps frozen `rtl/*.v` 100% untouched.)*

---

## 1.6 Block Diagrams (Three DUT Diagrams + Testbench Diagram)

### DUT Context Diagram (Copied From `arch_spec.md` §1)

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

### DUT Sub-Module Diagram (Copied From `uarch_spec.md` §1.1)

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

### DUT Pipeline / Datapath Diagram (Copied From `uarch_spec.md` §1.3; See §1.4 For Full Latency Table)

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

### UVM Testbench Diagram Around DUT (`fifo_tb`)

```mermaid
flowchart LR
    TEST["Test (fifo_*_test)"] --> VSQ["fifo_virtual_sequencer"]
    subgraph ENV["fifo_tb (uvm_env)"]
        VSQ --> WSQR
        VSQ --> RSQR
        subgraph WR_AGT["fifo_wr_prod_agt_top / agent"]
            WSQR["fifo_wr_prod_sequencer"] --> WDRV["fifo_wr_prod_driver"]
            WMON["fifo_wr_prod_monitor"]
        end
        subgraph RD_AGT["fifo_rd_cons_agt_top / agent"]
            RSQR["fifo_rd_cons_sequencer"] --> RDRV["fifo_rd_cons_driver"]
            RMON["fifo_rd_cons_monitor"]
        end
        SB["fifo_scoreboard (fifo_wr_h, fifo_rd_h)"]
        COV["fifo_coverage"]
    end
    DUT["async_fifo (DUT) + fifo_sva bind"]
    WDRV -- "fifo_wr_if: w_en, din" --> DUT
    DUT -- "fifo_wr_if: full, overflow" --> WMON
    RDRV -- "fifo_rd_if: r_en" --> DUT
    DUT -- "fifo_rd_if: empty, underflow, dout" --> RMON
    WMON -- "monitor_port" --> SB
    RMON -- "monitor_port" --> SB
    WMON -- "monitor_port" --> COV
    RMON -- "monitor_port" --> COV
```

---

## 1.7 Traceability, Planned Test Suite, and Seed Policy

### Traceability Matrix

| Feature | Waveform | Coverpoint | Assertion | Checker | Test (`Part 5` name) | Status |
|---|---|---|---|---|---|---|
| `F-01` Reset init & release | `W-01` | `C-01` | `A-01`, `A-02`, `A-03` | `fifo_scoreboard` + SVA | `fifo_reset_test` | `Not done` |
| `F-02` Single/basic R/W & `dout` hold | `W-02` | `C-02`, `C-04`, `C-07`, `C-08` | `A-03`, `A-08`, `A-09` | `fifo_scoreboard` | `fifo_smoke_rw_test` | `Not done` |
| `F-03` Fill-to-full & overflow pulse | `W-03` | `C-02`, `C-03` | `A-04`, `A-05`, `A-09` | `fifo_scoreboard` (`OVF_PIN`) + SVA | `fifo_full_overflow_test` | `Not done` |
| `F-04` Drain-to-empty & underflow pulse | `W-04` | `C-04`, `C-05` | `A-06`, `A-07`, `A-08` | `fifo_scoreboard` (`UDF_PIN`) + SVA | `fifo_empty_underflow_test` | `Not done` |
| `F-05` Simultaneous R/W streaming | `W-05` | `C-06`, `C-08` | `A-10` | `fifo_scoreboard` + SVA | `fifo_sim_rw_test` | `Not done` |
| `F-06` Pointer MSB wrap-around (`>256`) | `W-06` | `C-06`, `C-07` | `A-11` | `fifo_scoreboard` + SVA | `fifo_wraparound_test` | `Not done` |
| `F-07` Async clock skew & CDC release | `W-07` | `C-09` | `A-11`, `A-12` | `fifo_scoreboard` + SVA | `fifo_async_clocks_test` | `Not done` |
| `F-08` Full corner data patterns & stress | `W-06` | `C-07`, `C-08` | `A-03` | `fifo_scoreboard` | `fifo_rand_stress_test` | `Not done` |
| `F-09` Parameterized geometry *(stretch)* | `W-03` | `C-10` | `A-01`..`A-11` | `fifo_scoreboard` | `fifo_param_sweep_test` | `Not done` |
| `F-10` Mid-operation reset *(stretch)* | `W-08` | `C-01`, `C-10` | `A-01`, `A-02` | `fifo_scoreboard` (reset flush) | `fifo_mid_reset_test` | `Not done` |

### Planned Test List (Directed, Fault, Random, Stretch)

| Test Class Name | Category | Virtual Sequence | Key Purpose |
|---|---|---|---|
| `fifo_reset_test` | Directed | `fifo_reset_vseq` | Verify reset state values and idle hold post-release |
| `fifo_smoke_rw_test` | Directed (Smoke — G3) | `fifo_smoke_rw_vseq` | Write 16 words, drain 16 words, confirm driver/monitor `sprint()` prints & 0 errors |
| `fifo_full_overflow_test` | Directed + Fault | `fifo_full_overflow_vseq` | Fill to `128`, inject `BAD_OVF` writes while full, drain & verify lossless queue |
| `fifo_empty_underflow_test` | Directed + Fault | `fifo_empty_underflow_vseq` | Inject `BAD_UDF` reads while empty (`dout` holds), push/pop normally afterward |
| `fifo_sim_rw_test` | Directed + Constrained | `fifo_sim_rw_vseq` | Run concurrent write and read bursts across empty, mid, and full zones |
| `fifo_wraparound_test` | Directed + Patterns | `fifo_wraparound_vseq` | Stream `300+` words (`00`, `FF`, `AA`, `55`, walking-1) across lap boundaries |
| `fifo_async_clocks_test` | Directed | `fifo_async_clocks_vseq` | Exercise fast-wr/slow-rd, slow-wr/fast-rd, and equal-skew clock regimes |
| `fifo_rand_stress_test` | Random | `fifo_rand_stress_vseq` | Mixed constrained-random delays, burst lengths, corner data, and fault pulses |
| `fifo_param_sweep_test` | Stretch (Directed) | `fifo_param_sweep_vseq` | Alternate `DATA_WIDTH`/`ADDR_WIDTH` build verification |
| `fifo_mid_reset_test` | Stretch (Directed) | `fifo_mid_reset_vseq` | Assert simultaneous `w_res=0, r_res=0` mid-stream and verify clean recovery |

### Seed Policy
- Every UVM simulation prints the active seed in the transcript (`+ntb_random_seed_automatic` on VCS; `-sv_seed random` on Questa/ModelSim; failing runs reproduce deterministically via `+ntb_random_seed=<seed>` / `-sv_seed <seed>`).
- Directed smoke/sanity tests run at least `1`–`2` seeds; `fifo_sim_rw_test` runs `3+` seeds; `fifo_rand_stress_test` runs `5+` distinct random seeds in regression (`make regress`) to close 100% functional coverage and hit every paired assertion `cover`.

---

## 1.8 Open Question (Gate G1)

- [x] **Verification Plan sign-off (`Minimum` vs. `Stretch`, `fifo_sva` bind):**  
  **Resolution (`Approve G1`):** Keep `F-01`..`F-08` as mandatory `Minimum` criteria for Gate `G4` sign-off, keep `F-09` (`fifo_param_sweep_test`) and `F-10` (`fifo_mid_reset_test`) as explicit `Stretch` tests, and host internal assertion/cover properties `A-10`..`A-12` in `tb/fifo_sva.sv` (`bind` to `async_fifo`) without touching frozen `rtl/*.v`.
