# Async FIFO Architecture Specification (D1)

**Mode:** `DESIGN` | **Stage:** `D1` | **Gate:** `D1` (**APPROVED via `Approve D1`**)  
**Date:** 2026-12-12

---

## 1. Purpose and Context

**Plain-English takeaway:** `async_fifo` is a dual-clock memory buffer that safely moves data bytes from a **write producer** running on `fw_clk` to a **read consumer** running on an independent **read clock** `fr_clk`, even when the two clocks have different frequencies or unknown phase relationships. It prevents data loss using `full`/`empty` backpressure and flags illegal accesses with 1-cycle `overflow`/`underflow` pulses.

### Context Diagram (Black Box)

*(Per Part 3.5, this diagram shows only external agents, pins, directions, and widths—no internal sub-modules.)*

```mermaid
flowchart LR
    CLK["Clock &amp; Reset Source"]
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

---

## 2. Functional Requirements and Non-Goals

### 2.1 Functional Requirements
1. **Dual-clock buffering:** Accept writes on rising `fw_clk` when `w_en && !full` and serve reads on rising `fr_clk` when `r_en && !empty` in strict First-In, First-Out (FIFO) order.
2. **Parameterized geometry:** Support compile-time `DATA_WIDTH` (default `8`) and `ADDR_WIDTH` (default `7`, depth $= 2^{\text{ADDR\_WIDTH}} = 128$, constrained to `ADDR_WIDTH >= 2`).
3. **Registered read output (`dout`):** On `posedge fr_clk` when `r_en && !empty`, latch the oldest stored word onto `dout` (1 `fr_clk` cycle read latency; hold previous `dout` when idle or empty).
4. **Full / Empty backpressure:** Assert `full = 1` when 128 unread entries are stored (blocking writes); assert `empty = 1` when 0 entries are stored (blocking reads).
5. **Overflow & Underflow error pulses:**
   - Assert registered `overflow = 1` for 1 `fw_clk` cycle after any `posedge fw_clk` where `w_en && full` (without corrupting pointers or memory).
   - Assert registered `underflow = 1` for 1 `fr_clk` cycle after any `posedge fr_clk` where `r_en && empty` (without corrupting pointers or `dout`).
6. **Reset state:** Active-low asynchronous resets (`w_res`, `r_res`) force `full = 0`, `overflow = 0`, `empty = 1`, `underflow = 0`, `dout = 0`, memory `= 0`, and all internal pointers/synchronizers `= 0`.

### 2.2 Explicit Non-Goals (Out of Scope)
- Non-power-of-2 FIFO depths or `ADDR_WIDTH < 2`.
- Combinational / First-Word Fall-Through (FWFT) `dout` mode.
- Almost-full / almost-empty programmable threshold flags or live occupancy count output ports.
- Independent mid-operation reset of only one clock domain while the peer clock domain continues active traffic.

---

## 3. Performance, Clocking, Reset, and Sizing Targets

### 3.1 Clocking, Reset, and Throughput Targets

| Parameter / Target | Value / Rule | Plain Explanation |
|---|---|---|
| **Write clock (`fw_clk`)** | Asynchronous to `fr_clk` (arbitrary frequency ratio & phase; e.g., 10–100+ MHz) | Write logic, write pointers, `full`, and `overflow` update on `posedge fw_clk`. |
| **Read clock (`fr_clk`)** | Asynchronous to `fw_clk` (e.g., 10–100+ MHz) | Read logic, read pointers, `empty`, `underflow`, and `dout` update on `posedge fr_clk`. |
| **Reset scheme** | Active-low asynchronous (`w_res`, `r_res`), asserted together at startup for $\ge 5$ cycles of the slower clock | Both domains clear independently on `negedge w_res` / `negedge r_res`; startup holds both low long enough for both domains to stabilize. |
| **Peak throughput** | 1 write per `fw_clk` (`!full`), 1 read per `fr_clk` (`!empty`) | Zero wait-state streaming while neither boundary flag is asserted. |
| **Read data latency** | 1 `fr_clk` cycle after accepted `r_en && !empty` | Registered `dout` improves timing closure vs. combinational RAM read. |
| **CDC flag release lag** | 2 destination-clock synchronizer stages + 1 flag register stage (~2–3 dest cycles) | `empty` drops ~2–3 `fr_clk` edges after a write; `full` drops ~2–3 `fw_clk` edges after a read (conservative/safe—never causes false reads/writes). |
| **Error pulse latency** | 1 clock cycle (`fw_clk` for `overflow`, `fr_clk` for `underflow`) | Registered error flag asserts on the cycle immediately following `w_en && full` or `r_en && empty`. |

### 3.2 Parameters

| Parameter | Default | Constraint | Meaning |
|---|---|---|---|
| `DATA_WIDTH` | `8` | `>= 1` (e.g., `8`, `16`, `32`) | Data bus width (`din`, `dout`, memory word width). |
| `ADDR_WIDTH` | `7` | `>= 2` | Memory index width; `DEPTH = 1 << ADDR_WIDTH` (`128`), pointer width `= ADDR_WIDTH + 1` (`8`). |

### 3.3 FIFO Depth Sizing Calculation
**Plain takeaway:** The FIFO only needs enough slots to store the **un-drained surplus** during a worst-case continuous write burst when writing is faster than reading, rounded up to a power of 2 for Gray-code wrapping.

- Let write frequency $= f_w$, write duty $= d_w$, burst size $= B$ words, read frequency $= f_r$, read duty $= d_r$:
  $$t_{\text{burst}} = \frac{B}{f_w \cdot d_w}, \qquad N_{\text{read}} = \left\lfloor B \cdot \frac{f_r \cdot d_r}{f_w \cdot d_w} \right\rfloor, \qquad D_{\min} = B - N_{\text{read}}$$
- **Worked example for `DEPTH = 128` (`ADDR_WIDTH = 7`):**  
  With $f_w = 100\text{ MHz}$ ($10\text{ ns}$), $f_r = 28.57\text{ MHz}$ ($35\text{ ns}$), continuous burst $B = 160$ words ($d_w = d_r = 1$):
  $$N_{\text{read}} = \left\lfloor \frac{1600\text{ ns}}{35\text{ ns}} \right\rfloor = 45 \implies D_{\min} = 160 - 45 = 115 \implies \text{next power of } 2 = 128.$$

### 3.4 MTBF & CDC Synchronizer Calculation
**Plain takeaway:** Passing 1-bit-changing Gray pointers through a 2-flip-flop synchronizer ($N = 2$) gives any metastable sample nearly one full destination clock period to settle before downstream comparison logic reads it.

$$\text{MTBF} = \frac{e^{t_{\text{res}} / \tau}}{T_0 \cdot f_{\text{clk}} \cdot f_{\text{data}}}, \qquad t_{\text{res}} = (N - 1) \cdot T_{\text{clk}} - t_{\text{su}}$$

- **Worked example ($N = 2$, $f_{\text{clk}} = 100\text{ MHz} \Rightarrow T_{\text{clk}} = 10\text{ ns}$, typical CMOS $\tau = 20\text{ ps}$, $T_0 = 0.1\text{ ns}$, $t_{\text{su}} = 0.1\text{ ns}$, $f_{\text{data}} = 50\text{ MHz}$):**  
  $t_{\text{res}} = 9.9\text{ ns} \Rightarrow t_{\text{res}} / \tau = 495 \Rightarrow \text{MTBF} \gg 10^{100}\text{ years}$. *(Note: If targeting $\ge 1\text{ GHz}$ clocks on slower nodes, $N = 3$ stages are recommended; RTL functional simulation verifies cycle-accurate 2-FF sync behavior and 1-bit Gray steps, whereas $\tau/T_0$ depend on the target silicon library.)*

---

## 4. Assumptions and Open Questions

### Assumptions
- `fw_clk` and `fr_clk` are free-running clocks once simulation starts (no clock gating inside the FIFO).
- Both `w_res` and `r_res` are asserted together during startup and any optional mid-operation reset recovery.
- `overflow` and `underflow` are 1-cycle registered pulses (not sticky latches).

### Open Questions (Gate D1)
- [x] **RTL convention at D3–D4 (vs. previous commit `2df04cb`):** Your previous `rtl/Async_fifo_rtl.sv` used SystemVerilog-style multi-module layout (`async_fifo`, `w_ptr_handler`, `r_ptr_handler` in one `.sv` file, port names `fw_clk`, `w_res`, `w_en`, `din`, `full`, `overflow`, `fr_clk`, `r_res`, `r_en`, `empty`, `underflow`, `dout`). Under the new rulebook's **Part 3.3 Verilog-2001 standards**, RTL uses one `.v` module per file, `` `default_nettype none ``/`` `default_nettype wire ``, `_i`/`_o`/`_n`/`_q` naming, and sized constants.  
  **Resolution (D1 approved default):** Keep exact external pin names (`fw_clk`, `w_res`, `w_en`, `din`, `full`, `overflow`, `fr_clk`, `r_res`, `r_en`, `empty`, `underflow`, `dout`) as the top-level DUT contract, and at **D3–D4** split into compliant Part 3.3 Verilog-2001 `.v` files.
