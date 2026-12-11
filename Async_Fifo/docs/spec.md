# Async FIFO Verification Specification (Phase 0)

**Status:** Phase 0 Baseline Frozen — Phase 1 V-plan ([docs/vplan.md](vplan.md)) drafted and awaiting Gate 1 review.

This document is the single source of truth for verifying the dual-clock asynchronous FIFO (`async_fifo` in [rtl/Async_fifo_rtl.sv](../rtl/Async_fifo_rtl.sv)). Every future phase—V-plan (`docs/vplan.md`), testbench architecture (`docs/architecture.md`), and RTL testbench (`tb/`, `tests/`, `sim/`)—must follow this spec without changing the DUT.

---

## 1. How This Async FIFO Works (Plain Overview)

An **asynchronous FIFO** safely passes data bytes from a **write clock domain** (`fw_clk`) to an independent **read clock domain** (`fr_clk`) that may run faster, slower, or out of phase.

- **Why Gray code is used:** When passing a multi-bit pointer across unrelated clocks, raw binary counters can change several bits at once (for example, `0111 -> 1000`), which risks sampling a corrupted mix of old and new bits on the other clock. **Gray code** changes only **1 bit per step**, so after passing through a **2-flip-flop (2-FF) synchronizer**, the receiving domain reads either the old pointer or the new pointer—never a corrupt half-updated value.
- **Why pointers are 1 bit wider than the address (`PTR_WIDTH = ADDR_WIDTH + 1`):** The lower 7 bits (`[6:0]`) index the 128-entry memory (`DEPTH = 128`). The extra top bit tracks how many times the pointer has wrapped around memory:
  - **Empty (`empty == 1`):** Write and read Gray pointers are identical (`g_rptr_next == sync_g_wptr`)—both are on the same lap at the same address.
  - **Full (`full == 1`):** Write and read Gray pointers point to the same memory slot, but the write pointer is one lap ahead. In Gray code, this corresponds to matching lower bits while the **top two MSBs are inverted** (`g_wptr_next == {~sync_g_rptr[PTR_WIDTH-1:PTR_WIDTH-2], sync_g_rptr[PTR_WIDTH-3:0]}`).
- **Why `dout` has 1-cycle read latency (registered output):** This FIFO is **not** First-Word Fall-Through (FWFT). When `r_en && !empty` is high on a rising edge of `fr_clk`, the DUT captures `mem[read_addr]` into the `dout` flip-flops, so the requested byte becomes valid on `dout` right after that clock edge (ready to sample on the next `fr_clk` rising edge).

---

## 2. Phase 0 Project Decisions

| Decision | Specification | Simple Explanation & Notes |
|---|---|---|
| **Design under test (DUT)** | User-provided RTL placed verbatim at `rtl/Async_fifo_rtl.sv` (top module `async_fifo`, sub-modules `w_ptr_handler`, `r_ptr_handler`). Strictly read-only for the agent. | `rtl/` must never be edited by the agent. Git `init` and baseline tagging will run once shell (`powershell` `%PATH%`) is available. |
| **Verification stack & free simulator** | **IEEE 1800-2017 SystemVerilog + UVM 1.2**, SVA (`assert` + paired `cover`), and SV `covergroup` functional coverage.<br>**Primary free simulator:** **AMD Vivado Simulator (`xsim`)** (free Standard Edition on Windows with built-in UVM 1.2, SVA, `covergroup`/`xcrg`, and waveform viewer). Code stays portable to Questa / VCS / Xcelium / DSim. | Chosen because free tools like Icarus Verilog lack UVM, `covergroup`, and concurrent SVA. If you later prefer another free tool (e.g., Verilator + Cocotb), we will adapt `sim/` and coverage before Phase 3. |
| **Scope — Minimum (must finish)** | Core Gray-coded dual-clock FIFO (`DATA_WIDTH = 8`, `ADDR_WIDTH = 7`, `DEPTH = 128`, `PTR_WIDTH = 8`):<br>1. **Reset behavior:** Both resets low force `full = 0`, `empty = 1`, `dout = 0`, pointers `= 0`, and `mem = 0`.<br>2. **Basic R/W & ordering:** Single and burst writes/reads preserve FIFO order with registered `dout` timing.<br>3. **Full protection:** Writing all 128 entries asserts `full = 1`; extra writes (`w_en && full`) are ignored without corrupting stored data.<br>4. **Empty protection:** Draining all entries asserts `empty = 1`; extra reads (`r_en && empty`) are ignored and `dout` holds its value.<br>5. **Wrap-around:** Continuous traffic past `128` (`ADDR_WIDTH` wrap) and `256` (`PTR_WIDTH` wrap) entries.<br>6. **Clock ratios:** Concurrent R/W under fast-write/slow-read, slow-write/fast-read, and nearly equal phase-shifted clocks.<br>7. **Data patterns:** All-`0` (`0x00`), all-`1` (`0xFF`), alternating (`0xAA`/`0x55`), walking-1/0, and random payloads.<br>8. **Gray-code step check:** `g_wptr` and `g_rptr` change at most 1 bit per clock. | Covers every core function implemented in `rtl/Async_fifo_rtl.sv`. |
| **Scope — Stretch (optional)** | 1. **Parameter sweeps:** Test smaller/wider configs (e.g., `DATA_WIDTH = 16/32`, `ADDR_WIDTH = 3/4/5`), keeping `ADDR_WIDTH >= 2`.<br>2. **Simultaneous mid-operation reset:** Assert `w_res = 0` and `r_res = 0` together during active traffic, then resume cleanly. | **Out of scope:** Asserting only `w_res` or only `r_res` mid-traffic while the other domain keeps running (this RTL clears `mem` on `w_res` and desynchronizes pointers if only one side resets). |
| **Fault or error model** | **DUT protection:** No dedicated `overflow` or `underflow` error pins exist; the DUT masks unsafe accesses internally via `(w_en && !full)` and `(r_en && !empty)`.<br>**Testbench stress/fault stimulus** (driven by sequences in `tests/`, never editing `rtl/`):<br>- Force `w_en = 1` while `full == 1` (overflow attempt).<br>- Force `r_en = 1` while `empty == 1` (underflow attempt).<br>- Simultaneous `w_en = 1` and `r_en = 1` right at empty, near-full, and full boundaries.<br>- Extreme clock skew/frequency ratios (e.g., 10:1, 1:10, prime periods) and `X`/`Z` output checks after reset. | Verifies the DUT cleanly blocks illegal writes/reads instead of corrupting data. |
| **Checkers** | **Scoreboard + Reference Model (`tb/`):** An independent SystemVerilog golden queue (sharing zero RTL code). On every `fw_clk` edge where `w_res && w_en && !full`, it pushes `din` into the golden queue. On every `fr_clk` edge where `r_res && r_en && !empty`, it expects `dout` on the **next** `fr_clk` edge to match the popped front item. It also tracks true occupancy and CDC sync latency bounds to sanity-check `full` and `empty`.<br>**SVA (`tb/` bound to interface/DUT):** Every `assert property` has a paired `cover property` so no check passes vacuously:<br>- Reset clears `full == 0`, sets `empty == 1`, clears `dout == 0`.<br>- No `X`/`Z` on `full`, `empty`, or `dout` out of reset.<br>- `dout` holds steady whenever `!(r_en && !empty)` out of reset.<br>- `g_wptr` and `g_rptr` change by at most 1 bit per step (`$onehot0(ptr ^ $past(ptr))`).<br>- Pointers do not advance on `w_en && full` or `r_en && empty`.<br>- Reachability covers for `full`, `empty`, simultaneous R/W, and wrap-around. | Scoreboard checks *what data comes out*; SVA checks *pin timing and protocol rules* every clock edge. |
| **Coverage goals & exclusions** | **In-scope functional covergroups:**<br>- Write handshake (`w_en` × `full`) and Read handshake (`r_en` × `empty`).<br>- Simultaneous activity (`{full, empty}` × `{w_en, r_en}`).<br>- Occupancy buckets (empty `0`, low `1..31`, mid `32..95`, high `96..127`, full `128`).<br>- Wrap-around transitions (`0x7F -> 0x80` and `0xFF -> 0x00`) on pointers.<br>- Clock-ratio modes (`fw_clk > fr_clk`, `fw_clk ~ fr_clk`, `fw_clk < fr_clk`).<br>- Data corners (`0x00`, `0xFF`, `0xAA`, `0x55`, walking-1/0, random).<br>**Deliberate exclusions:**<br>- Exhaustive all-$2^8$ (or $2^{\text{DATA\_WIDTH}}$) data values.<br>- `ADDR_WIDTH < 2` (illegal in RTL because `sync_g_rptr[PTR_WIDTH-3:0]` needs `PTR_WIDTH >= 3`).<br>- Gate-level timing / analog metastability.<br>- Single-sided mid-operation reset. | 100% functional coverage required on Phase 1 minimum-scope bins (or written, human-approved waivers). |
| **Reset behavior** | **Minimum scope:** Hold both `w_res = 0` and `r_res = 0` simultaneously at startup for at least 4 cycles of the slower clock with `w_en = 0`, `r_en = 0`, then release before starting traffic.<br>**Stretch scope:** Simultaneous mid-operation reset recovery. | Both `w_res` and `r_res` are **active-low asynchronous resets** (`negedge w_res`, `negedge r_res`). |
| **Hand-written vs. agent-assisted** | Agent placed `rtl/Async_fifo_rtl.sv` verbatim (now strictly read-only) and drafts `docs/`, `tb/`, `tests/`, and `sim/` one component at a time for review. Human approves Phase Gates 1–4, reviews each component, and plants mutation bugs in a copy of the DUT during Phase 4. | Ensures full understanding and review at every step. |

---

## 3. Exact DUT Contract (`rtl/Async_fifo_rtl.sv`)

### 3.1 Modules and Parameters

| Module | Instance / Role | Parameters (Defaults) | Constraint / Purpose |
|---|---|---|---|
| `async_fifo` | Top-level FIFO | `DATA_WIDTH = 8`, `ADDR_WIDTH = 7` | `DEPTH = 1 << ADDR_WIDTH` (`128`), `PTR_WIDTH = ADDR_WIDTH + 1` (`8`). Requires `ADDR_WIDTH >= 2`. |
| `w_ptr_handler` | `n1` (Write domain) | `PTR_WIDTH = 8` | Generates binary/Gray write pointers (`b_wptr`, `g_wptr`), syncs `g_rptr` via 2 FFs (`q0`, `sync_g_rptr`), drives `full`. Requires `PTR_WIDTH >= 3`. |
| `r_ptr_handler` | `n2` (Read domain) | `PTR_WIDTH = 8` | Generates binary/Gray read pointers (`b_rptr`, `g_rptr`), syncs `g_wptr` via 2 FFs (`q0`, `sync_g_wptr`), drives `empty`. Requires `PTR_WIDTH >= 3`. |

### 3.2 Port Table (DUT View)

| Signal | Direction | Width | Clock / Reset Domain | Meaning | Reset Value |
|---|---|---|---|---|---|
| `fw_clk` | `input` | `1` | Write clock | Write domain clock (actions occur on `posedge fw_clk`). | — |
| `w_res` | `input` | `1` | Write reset | Active-low async reset (`0` resets write pointers, sync FFs, `full`, and clears `mem`). | — |
| `w_en` | `input` | `1` | `fw_clk` | Write enable (`1` requests a write; accepted only if `full == 0`). | — |
| `din` | `input` | `DATA_WIDTH` | `fw_clk` | Write data input written into `mem[b_wptr[6:0]]` when accepted. | — |
| `full` | `output` | `1` | `fw_clk` | `1` when FIFO is full (blocks writes). Registered in `fw_clk`. | `1'b0` |
| `fr_clk` | `input` | `1` | Read clock | Read domain clock (actions occur on `posedge fr_clk`). | — |
| `r_res` | `input` | `1` | Read reset | Active-low async reset (`0` resets read pointers, sync FFs, `empty`, and `dout`). | — |
| `r_en` | `input` | `1` | `fr_clk` | Read enable (`1` requests a read; accepted only if `empty == 0`). | — |
| `empty` | `output` | `1` | `fr_clk` | `1` when FIFO is empty (blocks reads). Registered in `fr_clk`. | `1'b1` |
| `dout` | `output reg` | `DATA_WIDTH` | `fr_clk` | Registered read data output; updates on `posedge fr_clk` when `r_en && !empty`, holds otherwise. | `8'h00` |

### 3.3 Concrete Timing Rules to Keep in Mind
1. **Write acceptance:** If `w_en == 1` and `full == 0` at `posedge fw_clk`, `din` is stored in `mem` and the write pointer advances by 1 on that edge. If `full == 1`, `w_en` is ignored.
2. **Read latency (1 clock edge after acceptance):** If `r_en == 1` and `empty == 0` at `posedge fr_clk` cycle $k$, the DUT latches `mem[b_rptr[6:0]]` into `dout` via non-blocking assignment (`<=`). Therefore, the valid byte appears on `dout` right after cycle $k$'s rising edge and is sampled cleanly at `posedge fr_clk` cycle $k+1$ (note: if `empty` becomes `1` on cycle $k+1$, `dout` still holds the byte from cycle $k$'s accepted read).
3. **CDC lag (why `full` and `empty` clear a few cycles late):**
   - After a write into an empty FIFO, `g_wptr` must cross 2 `fr_clk` flip-flops (`q0`, `sync_g_wptr`) plus 1 `fr_clk` cycle for the registered `empty` flag (`empty <= empty_val`). So `empty` stays `1` safely for ~2–3 `fr_clk` edges before dropping to `0`.
   - Likewise, after a read from a full FIFO, `g_rptr` crosses 2 `fw_clk` flip-flops plus 1 `fw_clk` cycle for `full`, so `full` stays `1` safely for ~2–3 `fw_clk` edges before dropping to `0`.
   - This conservative delay is **normal and safe** (it prevents premature reads/writes), while the converse—failing to assert `full` when full or dropping `empty` when actually empty—would be a bug.

---

## 4. Open Environment Setup (For Later When Resuming)

1. Ensure `powershell` (`C:\Windows\System32\WindowsPowerShell\v1.0`) is on `%PATH%` so `run_command` can execute commands.
2. Run `git init`, commit the baseline, and tag the `rtl/Async_fifo_rtl.sv` commit as read-only baseline.
3. Confirm the free simulator (`xsim` or alternative) with a trivial compile check, then proceed to **Phase 1 (`docs/vplan.md`, `docs/waves/`)**.
