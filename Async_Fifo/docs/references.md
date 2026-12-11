# References

Numbered external references cited across `docs/` and `README.md`, with a quick note on why each is used.

1. Clifford E. Cummings, *"Simulation and Synthesis Techniques for Asynchronous FIFO Design"*, SNUG San Jose, 2002.
   - *Why we use it:* Explains the classic dual-clock Gray-code pointer and 2-FF synchronizer architecture (`full` inverted-MSB check and `empty` equality check) that this DUT follows.
2. IEEE Std 1800-2017, *IEEE Standard for SystemVerilog — Unified Hardware Design, Specification, and Verification Language*.
   - *Why we use it:* Defines the SystemVerilog interfaces, `covergroup` functional coverage, and SVA (`assert property` / `cover property`) rules we use in the testbench.
3. Accellera Systems Initiative, *Universal Verification Methodology (UVM) 1.2 Class Reference / User's Guide*.
   - *Why we use it:* Standard architecture for our driver, monitor, sequencer, agent, scoreboard, and tests.
4. AMD/Xilinx, *Vivado Design Suite User Guide: Logic Simulation (UG900)*.
   - *Why we use it:* Reference for compiling, running UVM/SVA simulations, and generating functional coverage reports (`xcrg`) in the free `xsim` simulator.
