# Project Changelog

All notable project milestones and any human-authorized changes to `rtl/` are logged here.
Per project rules, the agent never edits `rtl/`; any DUT edits are performed deliberately by the human and recorded in this log.

## Entries

- **2026-12-11 — Human RTL Update (`overflow` / `underflow`) & Spec Sizing Math + SVA Upgrade**
  - **Human edit to `rtl/Async_fifo_rtl.sv`:** Added registered 1-cycle `overflow` (`w_en && full` in `fw_clk`) and `underflow` (`r_en && empty` in `fr_clk`) output ports with active-low async reset (`0`).
  - Updated global `design-verification` reference docs (`verification-guide.md`, `SKILL.md`, `spec-check/SKILL.md`, and new `spec-template.md`) so Phase 0 `docs/spec.md` always includes plain-English design rationale, sizing/MTBF calculations, and exact DUT contracts.
  - Updated `docs/spec.md` with FIFO Depth Calculation, MTBF & 2-FF/3-FF synchronizer math, and the updated `overflow`/`underflow` DUT contract.
  - Updated `docs/vplan.md` (added `C-13`, `C-14`, `A-10`–`A-17`), `docs/waves/W-01.svg`/`W-03.svg`/`W-04.svg`, `docs/architecture.md`, `tb/` interfaces, transactions, monitors, `fifo_sva.sv` (`A-01`–`A-17`), `fifo_scoreboard.sv`, `fifo_coverage.sv`, and `tb_top.sv`.

- **2026-12-11 — Phase 3 Code Completed on Disk (Compile & Simulation Pending)**
  - Created `tb/tb_top.sv` (plusarg clock/phase generation, startup & optional mid-op reset, DUT wiring, SVA `bind`, `uvm_config_db` setup).
  - Created reusable UVM sequences (`tests/fifo_wr_burst_seq.sv`, `tests/fifo_rd_burst_seq.sv`, `tests/fifo_sim_rw_vseq.sv`), `tests/fifo_base_test.sv`, all 10 traceability tests (`tests/fifo_reset_test.sv` through `tests/fifo_mid_reset_test.sv`), and `tests/fifo_test_pkg.sv`.
  - Created Vivado `xsim` simulation scripts and portable filelist (`sim/filelist.f`, `sim/run_xsim.bat`, `sim/run_xsim.tcl`).
  - Marked compile & run status `PENDING` (no simulator executed yet due to missing `powershell` in `%PATH%` and unconfirmed simulator installation).

- **2026-12-11 — Phase 3 Batch 4 Created (4 Components)**
  - Created `tb/fifo_coverage.sv` (`C-01`–`C-12`, separating minimum and stretch covergroups and preserving `last_occ_before_rst` across reset flushes), `tb/fifo_vsequencer.sv`, `tb/fifo_env.sv`, and `tb/fifo_tb_pkg.sv`.
  - Marked compile status `PENDING` until `powershell` `%PATH%` and free simulator setup are resolved.

- **2026-12-11 — Phase 3 Batch 3 Created (4 Components)**
  - Created `tb/fifo_rd_monitor.sv`, `tb/fifo_rd_agent.sv`, `tb/fifo_sva.sv` (`A-01`–`A-09` with paired `cover` properties), and `tb/fifo_scoreboard.sv` (golden queue + occupancy/drain checks).
  - Marked compile status `PENDING` until `powershell` `%PATH%` and free simulator setup are resolved.

- **2026-12-11 — Phase 3 Batch 2 Created (4 Components)**
  - Created `tb/fifo_wr_monitor.sv`, `tb/fifo_wr_agent.sv`, `tb/fifo_rd_sequencer.sv`, and `tb/fifo_rd_driver.sv`.
  - Marked compile status `PENDING` until `powershell` `%PATH%` and free simulator setup are resolved.

- **2026-12-11 — Phase 3 Batch 1 Created & `fifo_ctrl_if` Removed**
  - Updated `docs/architecture.md` to remove `fifo_ctrl_if`; clocks/resets stay purely in `tb_top` (controlled via `+plusargs`), and stubbed `tb/fifo_ctrl_if.sv` as unused/pending deletion (cannot delete without shell).
  - Created 4 new TB files in batch mode: `tb/fifo_wr_seq_item.sv`, `tb/fifo_rd_seq_item.sv`, `tb/fifo_wr_sequencer.sv`, and `tb/fifo_wr_driver.sv`.
  - Marked compile status `PENDING` until `powershell` `%PATH%` and free simulator setup are resolved.

- **2026-12-11 — Phase 3 Component 3 Created (`tb/fifo_ctrl_if.sv`)**
  - Created `tb/fifo_ctrl_if.sv` (`fifo_ctrl_if`, managing `w_res`/`r_res`, clock periods/phase offset via `set_clocks()`, dual-domain `apply_reset()`, and reset synchronization events for scoreboard/coverage).
  - Marked compile status `PENDING` until `powershell` `%PATH%` and free simulator setup are resolved; stopped for human review.

- **2026-12-11 — Phase 3 Component 2 Created (`tb/fifo_rd_if.sv`)**
  - Created `tb/fifo_rd_if.sv` (`fifo_rd_if`, parameterized `DATA_WIDTH = 8`, bundling `fr_clk`, `r_res`, `r_en`, `empty`, `dout`).
  - Marked compile status `PENDING` until `powershell` `%PATH%` and free simulator setup are resolved; stopped for human review.

- **2026-12-11 — Phase 3 Started: Built Component 1 (`tb/fifo_wr_if.sv`)**
  - Recorded Gate 2 approval and started Phase 3 incremental build (one component at a time).
  - Created `tb/fifo_wr_if.sv` (`fifo_wr_if`, parameterized `DATA_WIDTH = 8`, bundling `fw_clk`, `w_res`, `w_en`, `din`, `full`).
  - Marked compile status `PENDING` until `powershell` `%PATH%` and free simulator setup are resolved; stopped for human review.

- **2026-12-11 — Phase 2 Testbench Architecture Completed (At Gate 2)**
  - Created `docs/architecture.md` defining two active UVM agents (`fifo_wr_agent` on `fw_clk`, `fifo_rd_agent` on `fr_clk`), top-level clock/reset control (`tb_top` + `fifo_ctrl_if`), bound SVA module (`fifo_sva`), independent golden-queue scoreboard (`fifo_scoreboard`), functional coverage (`fifo_coverage`), virtual sequencer/env, Mermaid block and sequence diagrams, and the 9-step Phase 3 build order.
  - Audited `docs/architecture.md` against `docs/spec.md` and `docs/vplan.md`; updated `docs/status.md` and stopped at **Gate 2** for human review before Phase 3.

- **2026-12-11 — Phase 1 V-Plan & Waveforms Completed (At Gate 1)**
  - Created `docs/vplan.md` covering features `F-01`–`F-10`, interface signal tables (`fw_clk`/`w_res` and `fr_clk`/`r_res`), coverpoints `C-01`–`C-12`, paired `assert + cover` properties `A-01`–`A-09`, Mermaid DUT/TB block diagram, and full traceability table.
  - Created SVG expected timing waveforms `docs/waves/W-01.svg` through `docs/waves/W-08.svg`.
  - Audited `docs/vplan.md` against `docs/spec.md` and `rtl/Async_fifo_rtl.sv`; updated `docs/status.md` and stopped at **Gate 1** for human review before Phase 2.

- **2026-12-10 — Phase 0 Completed & Explanation Style Standardized (Paused Before Phase 1)**
  - Placed user-uploaded `Async_fifo_rtl.sv` verbatim at `rtl/Async_fifo_rtl.sv` (now frozen and strictly read-only).
  - Updated `docs/spec.md` to match the exact DUT (`async_fifo`, `DATA_WIDTH=8`, `ADDR_WIDTH=7`, `DEPTH=128`, registered `dout`, active-low async resets `w_res`/`r_res`, 2-FF Gray synchronizers) and recorded the free simulator choice (**AMD Vivado `xsim`**, portable IEEE 1800-2017 / UVM 1.2).
  - Rewrote `docs/spec.md`, `docs/status.md`, `docs/references.md`, and added `.agents/rules/explanation-style.md` so all explanations stay clear, technical, and simple.
  - Updated global `design-verification` plugin docs (`rules/AGENTS.md`, `skills/design-verification/SKILL.md`, `skills/design-verification/references/verification-guide.md`) with the same technical-yet-simple explanation standard.
  - Corrected `docs/status.md` and `docs/changelog.md` to reflect that Phase 1 (`docs/vplan.md`, `docs/waves/`) had not been started yet and was paused at user request.

- **2026-12-10 — Phase 0 Initialization (Initial Draft)**
  - Created initial `docs/spec.md`, `docs/status.md`, `docs/changelog.md`, `docs/references.md`, and `.gitignore`.
  - Noted blocker: `run_command` fails with `powershell` missing from `%PATH%`.
