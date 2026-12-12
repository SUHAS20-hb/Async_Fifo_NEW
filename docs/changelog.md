# Design & Baseline Changelog

| Date | Tag / Version | Scope | Author / Trigger | Summary |
|---|---|---|---|---|
| 2026-12-12 | `rtl-freeze-v1` | `rtl/` (all 6 files) | Suhas H (`APPROVE FZ`) | Initial frozen Verilog-2001 RTL baseline (`async_fifo.v`, `w_ptr_handler.v`, `r_ptr_handler.v`, `cdc_sync.v`, `fifo_mem.v`, `async_fifo_defs.vh`). Verified via ModelSim `-vlog01compat -lint` (`0` errors/warnings), D5 sanity simulation (`WR_OK=559, RD_OK=559, OVF=4, UDF=1, ERRORS=0`), and D6 `/design-check` sign-off. |
