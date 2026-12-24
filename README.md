# AHB-Lite to APB4 Bridge: RTL Design and UVM Verification

An AHB-Lite slave to APB4 master bridge written in Verilog, verified with a self-checking SystemVerilog/UVM 1.2 testbench on QuestaSim 2021.2.

## Features

- 32-bit address and data, one AHB-Lite master, four APB4 slaves (4 KB each)
- Byte, halfword and word transfers with `PSTRB` generation
- SINGLE, INCR, INCR4/8/16 and WRAP4/8/16 bursts (one APB transfer per beat)
- APB wait states (`PREADY`) and protection mapping `PPROT = {~HPROT[0], 1'b1, HPROT[1]}`
- Two-cycle AHB `ERROR` response for `PSLVERR` and unmapped addresses

| Slave | Address range |
|---|---|
| 0 | `0x8000_0000 - 0x8000_0FFF` |
| 1 | `0x8000_1000 - 0x8000_1FFF` |
| 2 | `0x8000_2000 - 0x8000_2FFF` |
| 3 | `0x8000_3000 - 0x8000_3FFF` |

## Testbench architecture

```mermaid
flowchart LR
  TEST[UVM Test / Sequences] --> AHB[AHB Agent<br/>active master]
  AHB <--> DUT[AHB-to-APB Bridge]
  DUT <--> APB[4 x APB Agents<br/>reactive slaves]
  AHB -- monitor --> SB[Scoreboard + Coverage]
  APB -- monitor --> SB
```

- **AHB agent:** pipelined driver (overlapping address and data phases), beat-level monitor
- **APB agents:** memory model with configurable wait states and error addresses
- **Scoreboard:** per-slave reference memory, checks both the AHB and APB sides
- **SVA:** AHB, APB and bridge-level assertions connected with `bind`
- **Coverage:** AHB and APB covergroups with cross coverage

## Repository structure

```
rtl/          Bridge RTL
common/       Shared parameters, types and functions
ahb_agt/      AHB-Lite verification IP
apb_agt/      APB4 verification IP
sequences/    AHB sequences
tb/           Testbench top, env, scoreboard, coverage
testcase/     Base test and test groups
sva/          Assertions
sim/          Makefile, file lists, regression script
```

## How to run

Requirements: QuestaSim (tested with 2021.2_1), UVM 1.2, GNU Make, Perl.

```bash
git clone https://github.com/<username>/<repo>.git
cd <repo>

export BRIDGE_ROOT=$PWD
export AHB_AGT_ROOT=$PWD/ahb_agt
export APB_AGT_ROOT=$PWD/apb_agt
export UVM_HOME=<path_to_uvm-1.2>

cd sim
make build COV=ON
make run TESTNAME=random_test SEED=random COV=ON
```

| Command | Description |
|---|---|
| `./regress.pl` | Run all tests in `regress.cfg`, merge coverage, write `regress.rpt` |
| `./regress.pl -r` | Regenerate the report from existing logs |
| `make wave` | Open the latest waveform |
| `make cov_gui TESTNAME=IP_MERGE` | Browse the merged coverage |
| `make clean` | Remove generated files |

## Test list

| Group | Tests |
|---|---|
| Reset | `reset_default_test`, `reset_on_fly_test` |
| Write | `write_readback_test`, `no_aliasing_test`, `narrow_write_test`, `prot_mapping_test` |
| Read | `addr_decode_test`, `narrow_read_test`, `wait_state_test`, `wait_state_max_test` |
| Burst / back-to-back | `incr_burst_test`, `wrap_burst_test`, `incr_undef_burst_test`, `burst_narrow_test`, `invalid_transfer_test`, `b2b_same_type_test`, `b2b_mixed_test`, `b2b_cross_slave_test` |
| Error | `slverr_test`, `slverr_write_no_update_test`, `error_recovery_test`, `error_in_burst_test`, `unmapped_single_test`, `unmapped_burst_test` |
| Random | `random_test`, `random_cfg_test` |

## Results

**Regression: 30/30 runs passed** (26 tests, random tests run with 3 seeds each).

| Metric | Result |
|---|---|
| Functional coverage | 100% (163/163 bins) |
| Assertions (85) | 100%, no failures |
| Cover directives (33) | 100% |

DUT code coverage:

| Module | Statement | Branch | Toggle | FSM state / transition |
|---|---|---|---|---|
| `ahb_slv_interface` | 94.73% | 90.90% | 97.40% | - |
| `apb_controller` | 78.78% | 74.07% | 99.73% | 100% / 52.63% |

Most gaps in `apb_controller` come from branches that accept a new transfer directly in `S_ACCESS` or `S_ERR2`. `HREADYOUT` is still low in those cycles, so with `HREADY = HREADYOUT` these branches cannot be reached. The remaining missing FSM transitions are resets from intermediate states.

## Limitations

- Single AHB-Lite master, common clock and reset for both buses
- `HBURST` and `HMASTLOCK` are not used by the RTL
- APB slaves are behavioral models

## Author

**Phạm Ngọc Quý**, Electronics and Telecommunications Engineering Technology, HCMC University of Technology and Engineering.
Supervisor: Assoc. Prof. Phạm Ngọc Sơn.
