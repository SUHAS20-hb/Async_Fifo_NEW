# Async FIFO Microarchitecture Specification (D2)

**Mode:** `DESIGN` | **Stage:** `D2` | **Gate:** `D2` (**APPROVED via `APPROVE D2`**)  
**Parent Spec:** [arch_spec.md](file:///c:/Users/Hp/Documents/Async_Fifo/docs/arch_spec.md) (`APPROVE D1`)  
**Date:** 2026-12-12

---

## 1. Module Hierarchy, Diagrams, and Latency Table

**Plain-English takeaway:** To satisfy **Part 3.3 Verilog-2001 rules** cleanly (one module per `.v` file, dedicated CDC synchronizer modules, separate combinational vs. sequential blocks, zero inferred latches), the single-file prior design (`2df04cb`) is cleanly partitioned into **four leaf/functional modules plus one structural top wrapper**:
- `cdc_sync.v` isolates the 2-flip-flop clock-domain crossings (instantiated twice: `u_sync_r2w` and `u_sync_w2r`).
- `w_ptr_handler.v` owns write-domain pointers (`b_wptr_q`, `g_wptr_q`), `full_q`, `overflow_q`, and write enable/address generation (`w_fire_o`, `w_addr_o`).
- `r_ptr_handler.v` owns read-domain pointers (`b_rptr_q`, `g_rptr_q`), `empty_q`, `underflow_q`, and read enable/address generation (`r_fire_o`, `r_addr_o`).
- `fifo_mem.v` owns the dual-port storage array (`mem_q`) written on `fw_clk` and registered read output (`dout_q`) captured on `fr_clk`.
- `async_fifo.v` is a **pure structural wrapper** connecting external pins to the sub-modules with zero `always` blocks.

### 1.1 Sub-Module Diagram

*(Per Part 3.5: shows every `.v` file named identically, signal names with widths, and clock domain of each box; no flip-flop detail.)*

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

### 1.2 Hierarchy Table (One Row Per File)

| Sub-module | File path | Clock domain | Reset | Job |
|---|---|---|---|---|
| Definitions header | `rtl/async_fifo_defs.vh` | N/A | N/A | Compile-time default width macros (`DATA_WIDTH`, `ADDR_WIDTH`) and optional sim-check helpers |
| Top wrapper | `rtl/async_fifo.v` | Dual (`fw_clk`, `fr_clk`) | `w_res`, `r_res` | Structural top matching external pin contract; instantiates `w_ptr_handler`, `r_ptr_handler`, two `cdc_sync` instances, and `fifo_mem` |
| Write pointer & flag handler | `rtl/w_ptr_handler.v` | `fw_clk` | `w_res` (async low) | Computes `w_fire_o`, `w_addr_o`, `b_wptr_next`, `g_wptr_next`, `full_next`, `overflow_next`; registers `b_wptr_q`, `g_wptr_q`, `full_q`, `overflow_q` |
| Read pointer & flag handler | `rtl/r_ptr_handler.v` | `fr_clk` | `r_res` (async low) | Computes `r_fire_o`, `r_addr_o`, `b_rptr_next`, `g_rptr_next`, `empty_next`, `underflow_next`; registers `b_rptr_q`, `g_rptr_q`, `empty_q` (reset `1`), `underflow_q` |
| 2-FF CDC synchronizer | `rtl/cdc_sync.v` | Destination clock (`dst_clk_i`) | `dst_rst_n_i` (async low) | Generic 2-stage flip-flop synchronizer for Gray pointers (`sync_s1_q` -> `sync_s2_q`) |
| Dual-port FIFO memory | `rtl/fifo_mem.v` | Write: `fw_clk` / Read: `fr_clk` | `w_res` (clears `mem_q`), `r_res` (clears `dout_q`) | `DEPTH x DATA_WIDTH` RAM array `mem_q` written on `w_en_i`; registered `dout_q` read on `r_en_i` |

---

### 1.3 Pipeline / Datapath Diagram (Flip-Flop Boundaries)

*(Per Part 3.5: double-bordered `FF:` nodes mark every flip-flop stage; plain `comb:` nodes mark combinational logic; edges entering an `FF:` are `0 cycles` and edges leaving an `FF:` are `+1 cycle`. Subgraphs separate clock domains.)*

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

### 1.4 Latency Table

| Path | From | To | Flip-flops crossed | Latency (cycles) | Combinational depth between flops (notes) | Source in spec |
|---|---|---|---|---|---|---|
| Write store | `w_en`, `din` | `mem_q[w_addr]` | `mem_q` (1 FF) | 1 `fw_clk` cycle | `w_fire = w_en & ~full_q` + RAM write decode | `arch_spec.md` §2.1 Req 1, §3.1 |
| Write pointer update | `w_en` (with `!full`) | `b_wptr_q`, `g_wptr_q` | `b_wptr_q` / `g_wptr_q` (1 FF) | 1 `fw_clk` cycle | `+1` adder + binary-to-Gray XOR | `arch_spec.md` §3.1 |
| Full flag assertion | `w_en` on slot `DEPTH-1` | `full` pin (`full_q`) | `full_q` (1 FF) | 1 `fw_clk` cycle | `w_fire` -> `b_wptr_next` -> `g_wptr_next` -> MSB-2-inverted compare | `arch_spec.md` §2.1 Req 4, §3.1 |
| Overflow pulse | `w_en` while `full=1` | `overflow` pin (`overflow_q`) | `overflow_q` (1 FF) | 1 `fw_clk` cycle (1-cycle pulse) | 2-input AND (`w_en & full_q`) | `arch_spec.md` §2.1 Req 5, §3.1 |
| Accepted read output | `r_en` (with `!empty`) | `dout` pin (`dout_q`) | `dout_q` (1 FF) | 1 `fr_clk` cycle | `r_fire = r_en & ~empty_q` + RAM read mux | `arch_spec.md` §2.1 Req 3, §3.1 |
| Empty flag assertion | `r_en` on last entry | `empty` pin (`empty_q`) | `empty_q` (1 FF) | 1 `fr_clk` cycle | `r_fire` -> `b_rptr_next` -> `g_rptr_next` -> equality compare | `arch_spec.md` §2.1 Req 4, §3.1 |
| Underflow pulse | `r_en` while `empty=1` | `underflow` pin (`underflow_q`) | `underflow_q` (1 FF) | 1 `fr_clk` cycle (1-cycle pulse) | 2-input AND (`r_en & empty_q`) | `arch_spec.md` §2.1 Req 5, §3.1 |
| Write -> `empty` release (CDC) | `w_en` (into empty FIFO) | `empty` clears (`0`) | 4 FFs: `g_wptr_q` (`fw_clk`) -> `u_sync_w2r.sync_s1_q`, `sync_s2_q`, `empty_q` (`fr_clk`) | 1 `fw_clk` + 3 `fr_clk` cycles (+ 0..1 `fr_clk` CDC phase skew) | Gray equality compare before `empty_q` | `arch_spec.md` §3.1, §3.4 |
| Read -> `full` release (CDC) | `r_en` (from full FIFO) | `full` clears (`0`) | 4 FFs: `g_rptr_q` (`fr_clk`) -> `u_sync_r2w.sync_s1_q`, `sync_s2_q`, `full_q` (`fw_clk`) | 1 `fr_clk` + 3 `fw_clk` cycles (+ 0..1 `fw_clk` CDC phase skew) | Gray full compare before `full_q` | `arch_spec.md` §3.1, §3.4 |

---

## 2. Exact Port Tables

### 2.1 Top-Level Module: `async_fifo` (`rtl/async_fifo.v`)

**Parameters:** `DATA_WIDTH = 8` (`>= 1`), `ADDR_WIDTH = 7` (`>= 2`).  
**Derived localparams:** `DEPTH = (1 << ADDR_WIDTH)` (`128`), `PTR_WIDTH = ADDR_WIDTH + 1` (`8`).  
*(External pin names match the D1-approved top-level contract from `2df04cb`; all internal sub-modules use Part 3.3 `_i` / `_o` / `_n` naming.)*

| Signal | Dir | Width | Clock domain | Reset value | Description |
|---|---|---|---|---|---|
| `fw_clk` | `input` | `1` | Write clock | N/A | Write-domain clock (rising edge active) |
| `fr_clk` | `input` | `1` | Read clock | N/A | Read-domain clock (rising edge active) |
| `w_res` | `input` | `1` | Async (`fw_clk`) | N/A | Active-low asynchronous reset for write domain (`0` asserts reset) |
| `r_res` | `input` | `1` | Async (`fr_clk`) | N/A | Active-low asynchronous reset for read domain (`0` asserts reset) |
| `w_en` | `input` | `1` | `fw_clk` | N/A | Write request strobe; writes `din` when `w_en && !full` |
| `r_en` | `input` | `1` | `fr_clk` | N/A | Read request strobe; pops next entry to `dout` when `r_en && !empty` |
| `din` | `input` | `DATA_WIDTH` | `fw_clk` | N/A | Write data bus |
| `full` | `output` | `1` | `fw_clk` | `1'b0` | FIFO full flag (blocks writes while `1`) |
| `empty` | `output` | `1` | `fr_clk` | `1'b1` | FIFO empty flag (blocks reads while `1`) |
| `overflow` | `output` | `1` | `fw_clk` | `1'b0` | 1-cycle registered pulse asserting after any `posedge fw_clk` where `w_en && full` |
| `underflow` | `output` | `1` | `fr_clk` | `1'b0` | 1-cycle registered pulse asserting after any `posedge fr_clk` where `r_en && empty` |
| `dout` | `output` | `DATA_WIDTH` | `fr_clk` | `{DATA_WIDTH{1'b0}}` | Registered read data output; updates on accepted read, holds otherwise |

### 2.2 Sub-Module Port Tables

#### `w_ptr_handler` (`rtl/w_ptr_handler.v`)
**Parameters:** `ADDR_WIDTH = 7`, `PTR_WIDTH = ADDR_WIDTH + 1`.

| Signal | Dir | Width | Clock domain | Reset value | Description |
|---|---|---|---|---|---|
| `w_clk_i` | `input` | `1` | `fw_clk` | N/A | Write clock |
| `w_rst_n_i` | `input` | `1` | Async (`fw_clk`) | N/A | Active-low write reset |
| `w_en_i` | `input` | `1` | `fw_clk` | N/A | External write enable request |
| `sync_g_rptr_i` | `input` | `PTR_WIDTH` | `fw_clk` | N/A | Synchronized Gray read pointer from `u_sync_r2w` |
| `w_fire_o` | `output` | `1` | `fw_clk` (comb) | `1'b0` (when `w_en_i=0`) | Accepted write pulse (`w_en_i && !full_q`) to `fifo_mem` |
| `w_addr_o` | `output` | `ADDR_WIDTH` | `fw_clk` | `{ADDR_WIDTH{1'b0}}` | Lower `ADDR_WIDTH` bits of `b_wptr_q` to `fifo_mem` |
| `g_wptr_o` | `output` | `PTR_WIDTH` | `fw_clk` | `{PTR_WIDTH{1'b0}}` | Registered Gray write pointer to `u_sync_w2r` |
| `full_o` | `output` | `1` | `fw_clk` | `1'b0` | Registered full status flag (`full_q`) |
| `overflow_o` | `output` | `1` | `fw_clk` | `1'b0` | 1-cycle registered overflow error pulse (`overflow_q`) |

#### `r_ptr_handler` (`rtl/r_ptr_handler.v`)
**Parameters:** `ADDR_WIDTH = 7`, `PTR_WIDTH = ADDR_WIDTH + 1`.

| Signal | Dir | Width | Clock domain | Reset value | Description |
|---|---|---|---|---|---|
| `r_clk_i` | `input` | `1` | `fr_clk` | N/A | Read clock |
| `r_rst_n_i` | `input` | `1` | Async (`fr_clk`) | N/A | Active-low read reset |
| `r_en_i` | `input` | `1` | `fr_clk` | N/A | External read enable request |
| `sync_g_wptr_i` | `input` | `PTR_WIDTH` | `fr_clk` | N/A | Synchronized Gray write pointer from `u_sync_w2r` |
| `r_fire_o` | `output` | `1` | `fr_clk` (comb) | `1'b0` (since `empty_q=1`) | Accepted read pulse (`r_en_i && !empty_q`) to `fifo_mem` |
| `r_addr_o` | `output` | `ADDR_WIDTH` | `fr_clk` | `{ADDR_WIDTH{1'b0}}` | Lower `ADDR_WIDTH` bits of `b_rptr_q` to `fifo_mem` |
| `g_rptr_o` | `output` | `PTR_WIDTH` | `fr_clk` | `{PTR_WIDTH{1'b0}}` | Registered Gray read pointer to `u_sync_r2w` |
| `empty_o` | `output` | `1` | `fr_clk` | `1'b1` | Registered empty status flag (`empty_q`) |
| `underflow_o` | `output` | `1` | `fr_clk` | `1'b0` | 1-cycle registered underflow error pulse (`underflow_q`) |

#### `cdc_sync` (`rtl/cdc_sync.v`)
**Parameters:** `WIDTH = 8`, `RST_VAL = {WIDTH{1'b0}}` (fixed 2-stage synchronizer matching `arch_spec.md` §3.4 MTBF analysis).

| Signal | Dir | Width | Clock domain | Reset value | Description |
|---|---|---|---|---|---|
| `dst_clk_i` | `input` | `1` | Destination clock | N/A | Destination clock (`fw_clk` for r2w, `fr_clk` for w2r) |
| `dst_rst_n_i` | `input` | `1` | Async (`dst_clk_i`) | N/A | Active-low asynchronous reset in destination domain |
| `async_i` | `input` | `WIDTH` | Source clock | N/A | Gray-coded multi-bit pointer launching from source domain |
| `sync_o` | `output` | `WIDTH` | `dst_clk_i` | `RST_VAL` | Second synchronizer flip-flop output (`sync_s2_q`) |

#### `fifo_mem` (`rtl/fifo_mem.v`)
**Parameters:** `DATA_WIDTH = 8`, `ADDR_WIDTH = 7`, `DEPTH = (1 << ADDR_WIDTH)`.

| Signal | Dir | Width | Clock domain | Reset value | Description |
|---|---|---|---|---|---|
| `w_clk_i` | `input` | `1` | `fw_clk` | N/A | Write clock |
| `w_rst_n_i` | `input` | `1` | Async (`fw_clk`) | N/A | Active-low write reset; clears `mem_q` to zero per `arch_spec.md` §2.1 Req 6 |
| `w_en_i` | `input` | `1` | `fw_clk` | N/A | Qualified write enable (`w_fire`) |
| `w_addr_i` | `input` | `ADDR_WIDTH` | `fw_clk` | N/A | Write slot index (`0 .. DEPTH-1`) |
| `w_data_i` | `input` | `DATA_WIDTH` | `fw_clk` | N/A | Input write word (`din`) |
| `r_clk_i` | `input` | `1` | `fr_clk` | N/A | Read clock |
| `r_rst_n_i` | `input` | `1` | Async (`fr_clk`) | N/A | Active-low read reset; clears `dout_o` (`r_data_q`) |
| `r_en_i` | `input` | `1` | `fr_clk` | N/A | Qualified read enable (`r_fire`) |
| `r_addr_i` | `input` | `ADDR_WIDTH` | `fr_clk` | N/A | Read slot index (`0 .. DEPTH-1`) |
| `r_data_o` | `output` | `DATA_WIDTH` | `fr_clk` | `{DATA_WIDTH{1'b0}}` | Registered read output word (`dout_q`) |

---

## 3. Datapath, Buffer Sizing, and Pointer Arithmetic

### 3.1 FIFO Depth and Burst Sizing
Inherited directly from `arch_spec.md` §3.3:
- For write frequency $f_w$, write duty $d_w$, burst length $B$, read frequency $f_r$, read duty $d_r$:
  $$t_{\text{burst}} = \frac{B}{f_w \cdot d_w}, \qquad N_{\text{read}} = \left\lfloor B \cdot \frac{f_r \cdot d_r}{f_w \cdot d_w} \right\rfloor, \qquad D_{\min} = B - N_{\text{read}}$$
- With default `ADDR_WIDTH = 7`, `DEPTH = 2^7 = 128` words $\times$ `8` bits = `1024` bits (`128` bytes), accommodating up to $B = 160$ words at $f_w = 100\text{ MHz}$, $f_r = 28.57\text{ MHz}$ ($D_{\min} = 115 \le 128$).

### 3.2 Extra-Bit Pointer Encoding & Gray Arithmetic
**Plain-English takeaway:** Both binary pointers use one extra MSB (`PTR_WIDTH = ADDR_WIDTH + 1 = 8` bits) so we can distinguish "0 items stored (empty)" from "128 items stored (full)" even though the lower 7 address bits match.

- **Binary pointer split (`[7:0]` for default `ADDR_WIDTH = 7`):**
  - `b_ptr[ADDR_WIDTH-1:0]` (`[6:0]`): physical slot index `0 .. 127` in `mem_q`.
  - `b_ptr[ADDR_WIDTH]` (`[7]`): wrap / lap toggle bit.
- **Next binary pointer (explicitly sized for lint cleanliness):**
  - `w_fire = w_en_i & (~full_q)`
  - `b_wptr_next = b_wptr_q + {{(PTR_WIDTH-1){1'b0}}, w_fire}`
  - `r_fire = r_en_i & (~empty_q)`
  - `b_rptr_next = b_rptr_q + {{(PTR_WIDTH-1){1'b0}}, r_fire}`
- **Binary-to-Gray conversion (ensures only 1 bit toggles per step):**
  - `g_wptr_next = {1'b0, b_wptr_next[PTR_WIDTH-1:1]} ^ b_wptr_next`
  - `g_rptr_next = {1'b0, b_rptr_next[PTR_WIDTH-1:1]} ^ b_rptr_next`
- **Empty & Full detection (Cummings dual-clock Gray rule; requires `ADDR_WIDTH >= 2` so `PTR_WIDTH >= 3`):**
  - `empty_next = (g_rptr_next == sync_g_wptr_i)` (same lap & same slot).
  - `full_next  = (g_wptr_next == {~sync_g_rptr_i[PTR_WIDTH-1:PTR_WIDTH-2], sync_g_rptr_i[PTR_WIDTH-3:0]})`  
    *(Why top **two** Gray bits are inverted: in reflected Gray code, wrapping halfway around changes both MSB and MSB-1 relative to the same address one lap behind, while lower bits match. This requires at least 3 Gray bits, i.e., `ADDR_WIDTH >= 2`.)*
- **Note on `mem_q` reset (`Part 3.3` vs. `arch_spec.md` §2.1 Req 6):** Part 3.3 generally leaves wide datapath arrays unreset so synthesis maps FPGA BRAM / ASIC SRAM macros cleanly. However, `arch_spec.md` §2.1 Req 6 explicitly requires resetting `memory = 0` on `!w_res` (matching `2df04cb`). `fifo_mem.v` therefore resets `mem_q[0:DEPTH-1]` to `{DATA_WIDTH{1'b0}}` on `!w_rst_n_i`, and D6 sign-off will explicitly note the register-array synthesis implication.

---

## 4. State / Flag Transition Table (No Enumerated FSM)

`async_fifo` does not contain a central enumerated FSM; control state is represented by the synchronized occupancies (`EMPTY`, `PARTIAL`, `FULL`) plus the 1-cycle registered error pulses (`overflow_q`, `underflow_q`).

| Current state | Condition | Next state | Outputs (`full_q`, `empty_q`, `overflow_q`, `underflow_q`) | Notes |
|---|---|---|---|---|
| Any (async reset) | `!w_res` / `!r_res` | `EMPTY` | `full=0, empty=1, ovf=0, udf=0` | `b_wptr_q=0, g_wptr_q=0, b_rptr_q=0, g_rptr_q=0, mem_q=0, dout_q=0` |
| `EMPTY` (`empty=1, full=0`) | `w_en=0, r_en=0` | `EMPTY` | `full=0, empty=1, ovf=0, udf=0` | Idle; `dout` holds prior value |
| `EMPTY` (`empty=1, full=0`) | `r_en=1` (while `empty=1`) | `EMPTY` | `udf` pulses `1` for 1 `fr_clk` | `r_fire=0`; `b_rptr_q` and `dout_q` hold unchanged |
| `EMPTY` (`empty=1, full=0`) | `w_en=1` (`w_fire=1`) | `PARTIAL` (after CDC) | Write stores word 0; `empty` clears 3–4 `fr_clk` edges after `g_wptr_q` updates | Read domain safely sees `empty=1` until `sync_g_wptr` arrives |
| `PARTIAL` (`full=0, empty=0`) | `w_en=1` (next is not depth limit) | `PARTIAL` | `ovf=0`; `mem_q[w_addr] <= din`, write ptr `+1` | Peak 1 write per `fw_clk` |
| `PARTIAL` (`full=0, empty=0`) | `w_en=1` (reaches `DEPTH` unread) | `FULL` | `full` asserts `1` after 1 `fw_clk`; `ovf=0` | Accepted last free slot does NOT trigger `overflow` |
| `PARTIAL` (`full=0, empty=0`) | `r_en=1` (drains last unread) | `EMPTY` | `empty` asserts `1` after 1 `fr_clk`; `udf=0` | Accepted last valid word does NOT trigger `underflow` |
| `FULL` (`full=1, empty=0`) | `w_en=1` (while `full=1`) | `FULL` | `ovf` pulses `1` for 1 `fw_clk` | `w_fire=0`; `b_wptr_q` and `mem_q` preserved |
| `FULL` (`full=1, empty=0`) | `r_en=1` (`r_fire=1`) | `PARTIAL` (after CDC) | `dout` latches word on 1 `fr_clk`; `full` clears 3–4 `fw_clk` edges after `g_rptr_q` updates | Write domain stays protected by conservative `full=1` |

**Illegal state recovery:** `full && empty` simultaneously is mathematically unreachable after simultaneous reset recovery (`DEPTH >= 4`). An `` `ifndef SYNTHESIS `` assertion in `async_fifo.v` flags `full && empty` immediately; recovery from any unexpected power-on/reset skew is via asserting `w_res = 0` and `r_res = 0` together for $\ge 5$ slow-clock cycles.

---

## 5. Register Map

**N/A — No CPU/bus-addressable CSR register map exists** (`arch_spec.md` defines streaming FIFO ports only; there is no register address bus). For verification traceability (`Part 3.4`), all internal architectural state elements and their reset values are fixed below:

| Element | Location | Width | Type | Reset | Description |
|---|---|---|---|---|---|
| `mem_q[0:DEPTH-1]` | `fifo_mem.v` | `128 x 8b` | Storage array | `{DATA_WIDTH{1'b0}}` | Circular dual-clock data buffer (`w_res`) |
| `dout_q` (`dout`) | `fifo_mem.v` | `DATA_WIDTH` (`8b`) | Read data reg | `{DATA_WIDTH{1'b0}}` | Registered read output (`r_res`) |
| `b_wptr_q`, `g_wptr_q` | `w_ptr_handler.v` | `PTR_WIDTH` (`8b`) | Binary/Gray ptrs | `8'h00` | Write domain counters (`w_res`) |
| `full_q`, `overflow_q` | `w_ptr_handler.v` | `1b` each | Status / Error | `1'b0`, `1'b0` | Write backpressure and 1-cycle error pulse (`w_res`) |
| `b_rptr_q`, `g_rptr_q` | `r_ptr_handler.v` | `PTR_WIDTH` (`8b`) | Binary/Gray ptrs | `8'h00` | Read domain counters (`r_res`) |
| `empty_q`, `underflow_q` | `r_ptr_handler.v` | `1b` each | Status / Error | `1'b1`, `1'b0` | Read backpressure (`1` empty) and 1-cycle error pulse (`r_res`) |
| `u_sync_r2w` (`sync_s1_q`, `sync_s2_q`) | `cdc_sync.v` | `2 x 8b` | Synchronizer | `8'h00` | 2-FF `fr_clk -> fw_clk` Gray pointer sync (`w_res`) |
| `u_sync_w2r` (`sync_s1_q`, `sync_s2_q`) | `cdc_sync.v` | `2 x 8b` | Synchronizer | `8'h00` | 2-FF `fw_clk -> fr_clk` Gray pointer sync (`r_res`) |

---

## 6. CDC and Reset-Domain Crossing Plan

| Crossing ID | Source signal (domain) | Destination signal (domain) | Synchronizer / Protection | Why it is safe |
|---|---|---|---|---|
| `CDC-01` (`w2r`) | `g_wptr_q` (`fw_clk`) | `fr_sync_g_wptr` (`fr_clk`) | Dedicated 2-FF `cdc_sync #(.WIDTH(PTR_WIDTH)) u_sync_w2r` | Gray encoding guarantees at most **1 bit changes** per `fw_clk` edge; 2-FF `sync_s1_q` / `sync_s2_q` resolves metastability (`MTBF` in `arch_spec.md` §3.4). Conservative delay can make `empty` clear 2–3 `fr_clk` edges later, never early. |
| `CDC-02` (`r2w`) | `g_rptr_q` (`fr_clk`) | `fw_sync_g_rptr` (`fw_clk`) | Dedicated 2-FF `cdc_sync #(.WIDTH(PTR_WIDTH)) u_sync_r2w` | Same 1-bit Gray + 2-FF protection. Conservative delay can hold `full=1` slightly longer, never causing premature overwrite. |
| `CDC-03` (`RAM`) | `mem_q[w_addr]` written on `fw_clk` | `mem_q[r_addr]` read into `dout_q` on `fr_clk` | **Gray-pointer guarded handshake** (`w_fire` and `r_fire` mutually exclusive per slot) | Slot `k` is only readable after `CDC-01` delivers `g_wptr > k` (`empty=0`), and is not re-written until `CDC-02` delivers `g_rptr > k` (`full=0`). Data word never changes near a read clock edge. |
| `RDC-01` (`Reset`) | `w_res`, `r_res` (async active-low) | `fw_clk` & `fr_clk` FFs | Shared simultaneous assertion (`>= 5` slow-clock cycles per `arch_spec.md` §3.1) | All control/pointer/sync FFs reset asynchronously together so no stale post-reset pointer leaks across CDC once both resets release. *(Single-domain mid-run reset is explicitly out of scope per `arch_spec.md` §2.2.)* |

---

## 7. Corner Cases and Simulation Checks

| ID | Corner case | Expected hardware behavior | Guard / check (`D5` sanity + `` `ifndef SYNTHESIS `` RTL checks) |
|---|---|---|---|
| `CC-01` | Reset initialization & recovery | `empty=1, full=0, overflow=0, underflow=0, dout=0`, pointers `=0` | Immediate check after reset release in `tb_sanity_async_fifo.v` |
| `CC-02` | Write when `full == 1` | Write ignored (`mem_q` & `b_wptr_q` unchanged); `overflow=1` for 1 `fw_clk` cycle then `0` when `w_en` drops or `full` clears | RTL sim check + D5 backpressure scenario verifying no overwritten word |
| `CC-03` | Read when `empty == 1` | Read ignored (`b_rptr_q` & previous `dout_q` unchanged); `underflow=1` for 1 `fr_clk` cycle then `0` | RTL sim check + D5 empty-read scenario verifying `dout` hold & pulse width |
| `CC-04` | Pointer wrap-around at slot `127 -> 0` and `255 -> 0` | MSB bit `[7]` toggles `0 -> 1` on first wrap, `1 -> 0` on second wrap; `full` detects lap-ahead (`{2'b11...}` vs `0`) accurately | D5 multi-wrap / fill-drain-fill test across `> 256` transfers |
| `CC-05` | Simultaneous write & read (`w_en && r_en`) at mid-occupancy, empty, and full | Mid: both accept concurrently without error; Empty: write succeeds, read triggers `underflow=1`; Full: read succeeds, write triggers `overflow=1` | D5 simultaneous-access test + `` `ifndef SYNTHESIS `` check that `!(full && empty)` |
| `CC-06` | Asynchronous clock skew (fast wr / slow rd and slow wr / fast rd) | Zero data corruption or reordering; CDC lag within expected 2-FF sync bounds | D5 sweep with unequal non-multiple periods (e.g. `10 ns` / `17 ns` and `17 ns` / `10 ns`) |
| `CC-07` | Gray-code 1-bit transition property | Every transition of `g_wptr_q` and `g_rptr_q` has Hamming weight `1` (`$countones(prev ^ curr) == 1` in D4 sim guard) | `` `ifndef SYNTHESIS `` step check in `w_ptr_handler.v` / `r_ptr_handler.v` |

---

## 8. Plain-Language Pseudocode Per Non-Trivial Block

### `cdc_sync`
```text
on asynchronous falling edge of dst_rst_n_i:
    clear sync_s1_q and sync_s2_q to RST_VAL
on rising edge of dst_clk_i:
    sync_s1_q <= async_i
    sync_s2_q <= sync_s1_q
continuously drive sync_o from sync_s2_q
```

### `w_ptr_handler`
```text
combinational:
    w_fire_o      = (w_en_i == 1) and (full_q == 0)
    b_wptr_next   = b_wptr_q + (1 if w_fire_o else 0)
    g_wptr_next   = (b_wptr_next >> 1) xor b_wptr_next
    inv_sync_rptr = {~sync_g_rptr_i[PTR_WIDTH-1 : PTR_WIDTH-2], sync_g_rptr_i[PTR_WIDTH-3 : 0]}
    full_next     = (g_wptr_next == inv_sync_rptr)
    overflow_next = (w_en_i == 1) and (full_q == 1)
    w_addr_o      = b_wptr_q[ADDR_WIDTH-1 : 0]

on falling edge of w_rst_n_i (async reset):
    b_wptr_q <= 0; g_wptr_q <= 0; full_q <= 0; overflow_q <= 0
on rising edge of w_clk_i:
    b_wptr_q   <= b_wptr_next
    g_wptr_q   <= g_wptr_next
    full_q     <= full_next
    overflow_q <= overflow_next
```

### `r_ptr_handler`
```text
combinational:
    r_fire_o       = (r_en_i == 1) and (empty_q == 0)
    b_rptr_next    = b_rptr_q + (1 if r_fire_o else 0)
    g_rptr_next    = (b_rptr_next >> 1) xor b_rptr_next
    empty_next     = (g_rptr_next == sync_g_wptr_i)
    underflow_next = (r_en_i == 1) and (empty_q == 1)
    r_addr_o       = b_rptr_q[ADDR_WIDTH-1 : 0]

on falling edge of r_rst_n_i (async reset):
    b_rptr_q <= 0; g_rptr_q <= 0; empty_q <= 1; underflow_q <= 0
on rising edge of r_clk_i:
    b_rptr_q    <= b_rptr_next
    g_rptr_q    <= g_rptr_next
    empty_q     <= empty_next
    underflow_q <= underflow_next
```

### `fifo_mem`
```text
write domain (w_clk_i, async w_rst_n_i):
    if w_rst_n_i == 0:
        clear all DEPTH entries mem_q[0 .. DEPTH-1] to 0
    else if w_en_i == 1:
        mem_q[w_addr_i] <= w_data_i

read domain (r_clk_i, async r_rst_n_i):
    if r_rst_n_i == 0:
        r_data_q <= 0
    else if r_en_i == 1:
        r_data_q <= mem_q[r_addr_i]

continuously drive r_data_o from r_data_q
```

---

## 9. Open Question (Gate D2)

- [x] **RTL module partition & authorship at `D3`–`D4`:**  
  **Resolution (D2 approved default):** Proceed with this **5-module Verilog-2001 split** (`async_fifo.v`, `w_ptr_handler.v`, `r_ptr_handler.v`, `cdc_sync.v`, `fifo_mem.v`, plus `async_fifo_defs.vh`) preserving exact top-level external pins and cycle-identical behavior to `2df04cb` while complying with Part 3.3. Next is `D3` (headers and port skeletons), after which RTL bodies at `D4` are written by you by default unless you issue `WRITE RTL: all` (or `WRITE RTL: <module>`).
