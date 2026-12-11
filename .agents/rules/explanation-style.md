# Explanation Style Rule (Async FIFO Project)

Keep every explanation in this project—across `docs/`, testbench code comments, assertions, diagrams, failure triage, and responses—**technical yet simple**:

1. **Plain takeaway first, exact mechanics second:** State what something does and why it matters in plain words, then back it up with exact signal names (`fw_clk`, `fr_clk`, `w_en`, `r_en`, `full`, `empty`, `dout`), clock edges, widths, or equations.
2. **Make CDC and timing concrete:** For dual-clock FIFO behavior (Gray codes, 2-FF synchronizer lag, registered `dout` timing, pointer wrap-around), give a short concrete example or cycle-by-cycle trace so the timing is unmistakable.
3. **Explain the *why* in code comments:** Comment non-obvious design choices, sampling edges, and CDC constraints rather than restating obvious SystemVerilog syntax.
