# Pipeline assertions

`core_props.sv` binds into `pipeline_core`. It does not change the datapath. The checks sample signals on the rising clock edge. `yosys-slang` reads the concurrent `assert property` and `cover property` statements through `read_slang`. This tool version does not accept `|=>` or `##`, so the next-cycle checks use `$past` in a concurrent property.

The formal top holds reset for the first clock and then releases it. Instruction words and load data are unconstrained inputs. `ASIC_SYNTH` leaves the instruction and data memories outside the core; the harness ties external memory fault inputs low. This setup checks pipeline control for arbitrary instruction sequences, but it does not verify the memory arrays or memory access faults. The UART remains in the core. `SYNTHESIS` removes the core's simulation-only immediate assertions from this run.

## Checks

| Property | What it checks | Result |
| --- | --- | --- |
| `a_reset` | Reset clears pipeline valid bits and sets the PC to the reset vector. | Proven |
| `a_x0` | Register zero stays zero after reset. | Proven |
| `a_load_use` | A normal load-use stall holds fetch/decode for one cycle and inserts an EX bubble. | Bounded to 20 |
| `a_bubble_mem` | An invalid MEM stage cannot write data memory or UART. | Proven |
| `a_bubble_wb` | An invalid WB stage cannot write the register file. | Proven |
| `a_m_busy` | A busy M unit holding a valid EX instruction asserts the pipeline stall. | Bounded to 20 |
| `a_m_hold` | While the M unit is busy, fetch and decode do not advance. | Bounded to 20 |
| `a_forward_rs1` | EX/MEM forwarding wins for source register 1 when its producer matches. | Proven |
| `a_forward_rs2` | EX/MEM forwarding wins for source register 2 when its producer matches. | Proven |
| `a_redirect_flush` | A redirect clears the two younger stages while the redirecting instruction reaches MEM. | Bounded to 20 |
| `a_pc_aligned` | Fetch PC remains four-byte aligned. | Bounded to 20 |
| `a_target_trap` | A misaligned target records `mepc`, cause 0, and `mtval`, and blocks the jump's register write. | Bounded to 20 |

“Proven” means the property passed the depth-12 k-induction run with Boolector. “Bounded to 20” means BMC found no counterexample in 20 steps, while induction returned `UNKNOWN`. It is not an unbounded proof. The combined induction run also returned `UNKNOWN`; the per-property runs give the useful split. The four cover statements reached a normal load-use stall at step 3, a taken branch at step 3, divider busy at step 4, and a misaligned-target trap at step 3. Cover traces are in `build/sva/cover/engine_0/`.

The first version of `a_load_use` failed at step 4. The [VCD](load_use_illegal.vcd) shows an illegal instruction after a load. The hazard signal went high because the instruction named the loaded register, but the illegal-instruction trap had priority and changed the PC. The original property incorrectly required the PC to hold through that trap. The current property excludes a competing trap. No RTL fix was made for this failure.

The existing `./run_tests.sh` passes under both Icarus and Verilator: 14 directed testbenches, 24 C-model programs with 6582 retirements, and 49 official ISA tests with 0 failures and 1 listed skip. The separate M arithmetic random test checks 8512 operations in each simulator. The existing riscv-formal runner reports 46 pass, 0 fail, 0 error, and 0 timeout. Its M instruction checks use ALTOPS, so they do not prove real multiplier or divider arithmetic.

## Run

From the repository root:

```sh
source ~/oss-cad-suite/environment
sby -f -d build/sva/bmc formal/sva/core.sby bmc
sby -f -d build/sva/cover formal/sva/core.sby cover
python3 formal/sva/run.py
```

`core.sby` also has a combined `prove` task. `run.py` proves each assertion separately with two workers, writes logs under `build/sva/`, and saves status and nanosecond runtimes in [results.json](results.json). The final depth-20 BMC took 21 seconds and the depth-40 cover run took 1 second. Both are SymbiYosys elapsed clock times. The 12 individual induction jobs totaled 127624102583 ns of per-job elapsed time; that sum is not the wall time of the two-worker run.
