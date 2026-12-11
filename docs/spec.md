# Async FIFO Verification Specification (Phase 0)

**Status:** Frozen Baseline Updated for Hardware `overflow`/`underflow` Pins & Sizing Math — Reference for [docs/vplan.md](vplan.md) and [docs/architecture.md](architecture.md).

This document is the single source of truth for verifying the dual-clock asynchronous FIFO (`async_fifo` in [rtl/Async_fifo_rtl.sv](../rtl/Async_fifo_rtl.sv)). Every testbench component, assertion, and test must conform strictly to this specification without modifying `rtl/`.

---

## 1. Plain-English Design Overview

An **asynchronous FIFO** safely passes data bytes from a **write clock domain** (`fw_clk`) to an independent **read clock domain** (`fr_clk`) that may run faster, slower, or out of phase.

- **Why Gray code is used:** Passing a multi-bit binary pointer across unrelated clocks (for example, `0111 -> 1000` where 4 bits flip together) risks sampling a corrupted mix of old and new bits if a clock edge catches the transition. **Gray code** changes only **1 bit per step**, so after passing through a **2-flip-flop (2-FF) synchronizer**, the receiving domain captures either the old pointer or the new pointer—never a corrupt hybrid.
- **Why pointers are 1 bit wider than the memory address (`PTR_WIDTH = ADDR_WIDTH + 1`):** The lower 7 bits (`[6:0]`) index the 128-entry memory (`DEPTH = 128`). The extra MSB tracks wrap-around laps:
  - **Empty (`empty == 1`):** Write and read Gray pointers are identical (`g_rptr_next == sync_g_wptr`)—both are on the same lap at the same slot.
  - **Full (`full == 1`):** Both pointers point to the same slot, one lap apart. In Gray code, the **top two MSBs are inverted** while the remaining lower bits match (`g_wptr_next == {~sync_g_rptr[PTR_WIDTH-1:PTR_WIDTH-2], sync_g_rptr[PTR_WIDTH-3:0]}`).
- **Why `dout` has 1-cycle read latency (registered output):** This FIFO is **not** First-Word Fall-Through (FWFT). When `r_en && !empty` is sampled high on `posedge fr_clk`, `mem[b_rptr[6:0]]` is latched into the `dout` flip-flops, so the requested byte becomes valid right after that edge (for sampling on the next `fr_clk` rising edge).
- **Hardware `overflow` & `underflow` error pulses:** In addition to masking illegal writes (`w_en && !full`) and reads (`r_en && !empty`), `async_fifo` registers a **1-cycle error pulse** `overflow` (`w_en && full` in `fw_clk`) and `underflow` (`r_en && empty` in `fr_clk`) so upstream/downstream logic can detect rejected accesses.

---

## 2. Design & Sizing Calculations (Hardware Engineering Rationale)

### 2.1 FIFO Depth Calculation
**Plain takeaway:** A FIFO only needs to buffer the **un-drained surplus** generated during a worst-case continuous write burst when writing is faster than reading. Because Gray-code pointer wrap math uses power-of-2 indexing, we round up to the next power of 2 ($2^{\text{ADDR\_WIDTH}}$).

**General formula:**
Let write frequency $= f_w$ (period $T_w$), write active duty fraction $= d_w$, worst-case continuous burst length $= B$ words, read frequency $= f_r$ (period $T_r$), and read active duty fraction $= d_r$:
1. Burst duration:
   $$t_{\text{burst}} = \frac{B}{f_w \cdot d_w}$$
2. Words drained during that burst:
   $$N_{\text{read}} = \left\lfloor t_{\text{burst}} \cdot f_r \cdot d_r \right\rfloor = \left\lfloor B \cdot \frac{f_r \cdot d_r}{f_w \cdot d_w} \right\rfloor$$
3. Minimum required FIFO depth:
   $$D_{\min} = B - N_{\text{read}} = B - \left\lfloor B \cdot \frac{f_r \cdot d_r}{f_w \cdot d_w} \right\rfloor$$
4. Power-of-2 sizing for Gray pointers (plus optional 1–2 words of backpressure margin for 2-FF CDC release latency if continuous flow without `full` stalls is required):
   $$\text{DEPTH} = 2^{\text{ADDR\_WIDTH}} \ge D_{\min}$$

**Worked example matching this DUT (`ADDR_WIDTH = 7` → `DEPTH = 128`):**
Suppose $f_w = 100\text{ MHz}$ ($T_w = 10\text{ ns}$), $f_r = 28.57\text{ MHz}$ ($T_r = 35\text{ ns}$, matching our `F-06` fast-write/slow-read test), continuous burst $B = 160$ bytes, and $d_w = d_r = 1$:
- $t_{\text{burst}} = 160 \times 10\text{ ns} = 1600\text{ ns}$
- $N_{\text{read}} = \lfloor 1600\text{ ns} / 35\text{ ns} \rfloor = 45$ bytes read during the burst
- $D_{\min} = 160 - 45 = 115$ bytes buffered $\rightarrow$ next power of 2 is **`128` (`ADDR_WIDTH = 7`)**.

**RTL parameter constraint:** `w_ptr_handler` ([line 121](../rtl/Async_fifo_rtl.sv#L121)) selects `sync_g_rptr[PTR_WIDTH-3:0]`, which requires `PTR_WIDTH >= 3`, i.e., **`ADDR_WIDTH >= 2` (`DEPTH >= 4`)**.

---

### 2.2 MTBF (Mean Time Between Failures) & Synchronizer Stage Sizing
**Plain takeaway:** When a pointer changes close to a destination clock edge, the first synchronizer flip-flop (`q0`) can enter **metastability** (hovering briefly between `0` and `1`). Adding a second flip-flop (`sync_g_wptr` / `sync_g_rptr`) gives `q0` nearly a full clock period to settle before downstream logic reads it, boosting MTBF exponentially.

**MTBF equation:**
$$\text{MTBF} = \frac{e^{t_{\text{res}} / \tau}}{T_0 \cdot f_{\text{clk}} \cdot f_{\text{data}}}$$
where:
- $f_{\text{clk}}$ = destination sampling clock frequency (`fr_clk` for `g_wptr`, `fw_clk` for `g_rptr`)
- $f_{\text{data}}$ = toggle rate of each crossing bit ($\le f_{\text{src}} / 2$ per Gray bit on continuous back-to-back transfers)
- $t_{\text{res}} = (N - 1) \cdot T_{\text{clk}} - t_{\text{su}} - t_{\text{comb}}$ = available resolution time across $N$ synchronizer stages (here **$N = 2$** stages `q0` and `sync_*`, with zero combinational logic between them so $t_{\text{res}} \approx T_{\text{clk}} - t_{\text{su}}$)
- $\tau$, $T_0$ = silicon technology metastability decay constant and aperture window width (from target ASIC/FPGA standard-cell datasheet)

**Illustrative numerical examples (why $N = 2$ works at 100 MHz vs. when $N = 3$ is needed):**
- **Case A ($f_{\text{clk}} = 100\text{ MHz}$, $T_{\text{clk}} = 10\text{ ns}$, typical 28nm CMOS $\tau = 20\text{ ps}$, $T_0 = 0.1\text{ ns}$, $t_{\text{su}} = 0.1\text{ ns}$, $f_{\text{data}} = 50\text{ MHz}$):**
  - $N = 2 \Rightarrow t_{\text{res}} = 10 - 0.1 = 9.9\text{ ns} \Rightarrow t_{\text{res}} / \tau = 495 \Rightarrow \text{MTBF} = \frac{e^{495}}{0.1\times 10^{-9} \cdot 10^8 \cdot 5\times 10^7} \gg 10^{100}$ years.
- **Case B (High-speed $f_{\text{clk}} = 1\text{ GHz}$, $T_{\text{clk}} = 1\text{ ns}$ on a slower $\tau = 50\text{ ps}$ node):**
  - $N = 2 \Rightarrow t_{\text{res}} = 0.9\text{ ns} \Rightarrow t_{\text{res}} / \tau = 18 \Rightarrow \text{MTBF} \approx \frac{e^{18}}{0.1\times 10^{-9} \cdot 10^9 \cdot 5\times 10^8} \approx 1.3\text{ ms}$ (unsafe!).
  - Upgrading to **$N = 3$ stages** doubles resolution time ($t_{\text{res}} = 1.9\text{ ns} \Rightarrow t_{\text{res}} / \tau = 38$), lifting MTBF by $e^{20} \approx 4.8\times 10^8\times$ into multi-year reliability.

**RTL verification vs. physical sign-off boundary:** Functional RTL simulation treats flip-flops as zero-delay ideal registers (it does not model analog $\tau / T_0$ decay). Therefore, our testbench verifies **1-bit Gray transitions (`A-06`)**, **Gray encoding consistency (`A-14`)**, and **2-FF cycle synchronization behavior (`W-02`, `W-06`, `A-15`)**, while analog $\tau / T_0$ MTBF closure belongs to target-library STA/CDC sign-off.

---

## 3. Phase 0 Verification Decisions

| Decision | Specification | Simple Explanation & Notes |
|---|---|---|
| **Design under test (DUT)** | User-updated RTL at `rtl/Async_fifo_rtl.sv` (`async_fifo`, `w_ptr_handler`, `r_ptr_handler`). Strictly read-only for the agent. | Includes human-added registered `overflow` & `underflow` pulses. Git baseline tag pending shell/Linux run. |
| **Verification stack & simulators** | **IEEE 1800-2017 SystemVerilog + UVM 1.2**, SVA (`assert` + paired `cover`), and SV `covergroup` functional coverage.<br>**Targets:** Linux **Synopsys VCS + Verdi / QuestaSim** (`sim/Makefile`) and free Windows **AMD Vivado `xsim`** (`sim/run_xsim.bat`). | Portable IEEE 1800-2017 / UVM 1.2 code runs across VCS, Questa, and `xsim`. |
| **Scope — Minimum (must finish)** | Core Gray-coded dual-clock FIFO (`DATA_WIDTH = 8`, `ADDR_WIDTH = 7`, `DEPTH = 128`, `PTR_WIDTH = 8`):<br>1. **Reset:** Forces `full=0`, `overflow=0`, `empty=1`, `underflow=0`, `dout=0`, `mem=0`, pointers `=0`.<br>2. **Basic R/W & ordering:** Single and burst writes/reads preserve FIFO order with 1-cycle registered `dout`.<br>3. **Full & `overflow`:** Asserts `full=1` at 128 entries; writes when `full=1` freeze pointers/memory and pulse `overflow=1` for 1 `fw_clk` cycle.<br>4. **Empty & `underflow`:** Asserts `empty=1` when drained; reads when `empty=1` freeze pointers/`dout` and pulse `underflow=1` for 1 `fr_clk` cycle.<br>5. **Wrap-around:** Continuous traffic past `128` (`ADDR_WIDTH` wrap) and `256` (`PTR_WIDTH` wrap).<br>6. **Clock ratios:** Concurrent R/W under fast-W/slow-R, ~equal skewed, and slow-W/fast-R.<br>7. **Data patterns:** `0x00`, `0xFF`, `0xAA`, `0x55`, walking-1/0, random.<br>8. **Gray & CDC invariants:** 1-bit Gray steps, Gray equation match, bounded CDC flag release. | Matches every hardware feature in `rtl/Async_fifo_rtl.sv`. |
| **Scope — Stretch (optional)** | 1. **Parameter sweeps:** `DATA_WIDTH = 16/32`, `ADDR_WIDTH = 3/4/5` (`ADDR_WIDTH >= 2`).<br>2. **Simultaneous mid-operation reset:** Assert `w_res=0` and `r_res=0` together mid-traffic, then recover cleanly. | **Out of scope:** Single-sided mid-op reset on only `w_res` or `r_res`. |
| **Fault or error model** | **DUT-generated faults:** Registered 1-cycle `overflow` (`w_en && full` in `fw_clk`) and `underflow` (`r_en && empty` in `fr_clk`) pulses, while internally protecting `mem`, pointers, and `dout`.<br>**Testbench-injected stress** (in `tests/` only): sustained writes while `full==1`, reads while `empty==1`, simultaneous boundary contention, skewed clocks, and X/Z checks. | Combines both hardware error-flag reporting and non-corruption protection. |
| **Checkers** | **Scoreboard + Golden Queue (`tb/`):** Independent `golden_q[$]` checking FIFO data ordering on accepted reads, checking registered `overflow` & `underflow` flags 1 cycle after illegal write/read attempts, and verifying queue drain.<br>**SVA (`tb/` bound to `async_fifo`):** `A-01`–`A-17`, every `assert` paired with `cover` (reset values, no X/Z, pointer & memory freeze on `full`, pointer & `dout` freeze on `empty`, `dout` hold, 1-bit Gray step, Gray encoder check, modulo pointer increment, `0 <= occ <= DEPTH`, no-missed-`full`/`empty`, `mem`-to-`dout` read check, bounded CDC liveness, exact `overflow`/`underflow` pulse behavior). | Reference model shares zero code with `rtl/`. |
| **Coverage goals & exclusions** | **Minimum covergroups (`C-01`–`C-10`, `C-13`–`C-14`):** Reset states, write/read handshakes, simultaneous R/W overlap, occupancy buckets, flag transitions, pointer wrap-around, clock ratios, data patterns, Gray step Hamming distance, and `overflow`/`underflow` pulse (`0=>1=>0`) coverage.<br>**Stretch (`C-11`–`C-12`):** Parameter sweeps & mid-op reset.<br>**Exclusions:** Exhaustive $2^{\text{DATA\_WIDTH}}$ data values, `ADDR_WIDTH < 2`, analog SDF/MTBF timing, single-domain mid-op reset. | 100% functional coverage required on Phase 1 minimum bins (or written waivers). |
| **Reset behavior** | **Minimum:** Simultaneous active-low startup reset (`w_res=0`, `r_res=0`) held >= 5 slower clocks.<br>**Stretch:** Simultaneous mid-op reset (`F-10`). | Active-low asynchronous (`negedge w_res`, `negedge r_res`). |
| **Hand-written vs. agent-assisted** | Human owns `rtl/` (added `overflow`/`underflow` pulses). Agent drafts `docs/`, `tb/`, `tests/`, `sim/` for human review and gate sign-off. | Human plants mutation bugs during Phase 4. |

---

## 4. Exact DUT Contract (`rtl/Async_fifo_rtl.sv`)

### 4.1 Modules and Parameters

| Module | Instance / Role | Parameters (Defaults) | Constraint / Purpose |
|---|---|---|---|
| `async_fifo` | Top-level FIFO | `DATA_WIDTH = 8`, `ADDR_WIDTH = 7` | `DEPTH = 1 << ADDR_WIDTH` (`128`), `PTR_WIDTH = ADDR_WIDTH + 1` (`8`). Requires `ADDR_WIDTH >= 2`. |
| `w_ptr_handler` | `n1` (Write domain) | `PTR_WIDTH = 8` | Write binary/Gray pointers, 2-FF `g_rptr` sync (`q0`, `sync_g_rptr`), `full`. Requires `PTR_WIDTH >= 3`. |
| `r_ptr_handler` | `n2` (Read domain) | `PTR_WIDTH = 8` | Read binary/Gray pointers, 2-FF `g_wptr` sync (`q0`, `sync_g_wptr`), `empty`. Requires `PTR_WIDTH >= 3`. |

### 4.2 Port Table (DUT View)

| Signal | Direction | Width | Clock / Reset Domain | Meaning | Reset Value |
|---|---|---|---|---|---|
| `fw_clk` | `input` | `1` | Write clock | Rising-edge write clock (`posedge fw_clk`). | — |
| `w_res` | `input` | `1` | Write reset | Active-low async reset (`0` resets write pointers, sync FFs, `full`, `overflow`, and clears `mem`). | — |
| `w_en` | `input` | `1` | `fw_clk` | Write request; writes `din` and advances pointer iff `w_en && !full`. | — |
| `din` | `input` | `DATA_WIDTH` | `fw_clk` | Write payload written to `mem[b_wptr[ADDR_WIDTH-1:0]]` when accepted. | — |
| `full` | `output` | `1` | `fw_clk` | Registered full flag (`1` = FIFO full, writes blocked). | `1'b0` |
| `overflow` | `output reg` | `1` | `fw_clk` | Registered 1-cycle overflow pulse (`1` on cycle after `w_en && full`, `0` otherwise). | `1'b0` |
| `fr_clk` | `input` | `1` | Read clock | Rising-edge read clock (`posedge fr_clk`). | — |
| `r_res` | `input` | `1` | Read reset | Active-low async reset (`0` resets read pointers, sync FFs, `empty`, `underflow`, and `dout`). | — |
| `r_en` | `input` | `1` | `fr_clk` | Read request; latches `dout` and advances pointer iff `r_en && !empty`. | — |
| `empty` | `output` | `1` | `fr_clk` | Registered empty flag (`1` = FIFO empty, reads blocked). | `1'b1` |
| `underflow` | `output reg` | `1` | `fr_clk` | Registered 1-cycle underflow pulse (`1` on cycle after `r_en && empty`, `0` otherwise). | `1'b0` |
| `dout` | `output reg` | `DATA_WIDTH` | `fr_clk` | Registered read payload; updates after `posedge fr_clk` when `r_en && !empty`, holds otherwise. | `{DATA_WIDTH{1'b0}}` |

### 4.3 Concrete Timing Rules
1. **Write acceptance & `overflow` timing:** At `posedge fw_clk` cycle $k$:
   - If `w_en && !full`, `din` is written to `mem` and `b_wptr` increments; `overflow <= 0`.
   - If `w_en && full`, `mem` and `b_wptr` freeze, and `overflow <= 1` (observed high on cycle $k+1$ Active region, returning to `0` on cycle $k+2$ if `!(w_en && full)` on cycle $k+1$).
2. **Read latency & `underflow` timing:** At `posedge fr_clk` cycle $k$:
   - If `r_en && !empty`, `dout <= mem[b_rptr[6:0]]` (sampled on cycle $k+1$) and `b_rptr` increments; `underflow <= 0`.
   - If `r_en && empty`, `dout` and `b_rptr` freeze, and `underflow <= 1` (observed high on cycle $k+1$ Active region).
3. **2-FF CDC lag:** `empty` safely lags a write by ~2–3 `fr_clk` cycles (`q0`, `sync_g_wptr`, `empty`), and `full` safely lags a read by ~2–3 `fw_clk` cycles (`q0`, `sync_g_rptr`, `full`).
