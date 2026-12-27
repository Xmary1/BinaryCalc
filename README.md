# BinaryCalc (SystemVerilog / Verilog)

A modular digital calculator and serial-output system originally designed during **AMD Summer Practice 2025** (July–August 2025) and later debugged, refactored to a single clock domain, and verified with a self-checking testbench.

## Architecture

`BinaryCalc` integrates 11 sub-modules into a synchronous digital pipeline:

```mermaid
flowchart LR
    In[InA, InB, In0, SEL] --> M123[Input Muxes m1–m3]
    Key[InputKey, ValidCmd] --> EL[electronic_lock FSM]
    EL -->|Active, Mode| CTRL[Controller_1 FSM]
    EL -->|Active| M123
    EL -->|Active| FD[frequency_divider]
    M123 --> ALU[8-bit ALU]
    M123 --> CON[concatenator 32-bit]
    ALU -->|out, flag| CON
    CON --> MEM[256x32 RAM]
    CON --> M4[Output Mux m4]
    MEM --> M4
    EL -->|Mode| M4
    CTRL -->|RW, Valid| MEM
    CTRL -->|Sample, StartTx| ST[serial_transceiver]
    FD -->|ClkTx| ST
    M4 --> ST
    ST -->|DataOut, DoutValid| Out[32-bit Serial Out]
```

* **`electronic_lock`:** 6-state FSM requiring the serial unlock sequence `1-0-1-0` on `InputKey`, followed by a `Mode` bit (`0` = direct serial transmission, `1` = memory write/read mode).
* **`Controller_1`:** 6-state FSM coordinating memory writes, memory reads, serial sampling, transmission start, and `CalcBusy`.
* **`ALU`:** 8-bit arithmetic logic unit supporting 13 operations (`sel = 0..12`: `+`, `-`, `*`, `/`, `<<`, `>>`, `&`, `|`, `^`, `~^`, `~&`, `>`, `==`) with sized overflow checks and divide-by-zero protection.
* **`concatenator` & `memory`:** Packs each transaction into a 32-bit word and stores/retrieves it from a parameterized `256 × 32-bit` synchronous RAM (`WIDTH = 8`, `DATA_WIDTH = 32`).
* **`frequency_divider`:** Configurable 4-bit half-period clock divider generating `ClkTx` (divide-by-`2*T`, defaulting to `T = 2`).
* **`serial_transceiver`:** 4-state FSM using a synchronous rising-edge detector (`tx_tick`) on `ClkTx` to serialize 32-bit words MSB-first onto `DataOut` within a single `Clk` domain.

## 32-Bit Packet Format

| Bits | Field | Description |
| :--- | :--- | :--- |
| `[31:28]` | `flag` | `0` = OK, `1` = ADD overflow, `2` = MUL overflow, `3` = SUB underflow, `4` = DIV by zero |
| `[27:24]` | `sel` | Lower 4 bits of ALU opcode (`SEL[3:0]`) |
| `[23:16]` | `out` | 8-bit ALU result |
| `[15:8]` | `B` | Operand B |
| `[7:0]` | `A` | Operand A |

## Bugs Found & Fixed (Post-Practice Refactor)

The initial summer-practice submission compiled only under relaxed simulator settings and output zeros during simulation. Refactoring resolved:

* **Inverted mux select & port types:** Replaced `~Active_wire` with `Active_wire` on `m1–m3` (unlocking previously routed `In0 = 0` into the ALU) and changed top-level submodule-driven outputs from `output reg` to `output wire`.
* **Multiple drivers & latches:** Removed duplicate assignments to `Active`, `Mode`, and `TxDone`; added default assignments in `serial_transceiver` and `ALU` combinational blocks to eliminate inferred latches and `X` propagation.
* **Single-clock serial transceiver:** Replaced dual-clock (`Clk` / `ClkTx`) writes to `shift_reg` with a synchronous `tx_tick` edge detector, preserved sampled RAM data across `load`, and held the 32nd bit for a full `ClkTx` period before asserting `TxDone`.
* **Memory-read FSM path:** Fixed `Controller_1` (`START_TRANSFER` and `READMEMORY`) so `Mode = 1` read transactions no longer abort back to `IDLE`.
* **ALU edge cases:** Replaced the `a > 15 && b > 15` multiplication overflow heuristic with a 16-bit product check (`prod > 255`) and added a divide-by-zero guard returning `0` with `flag = 4`.
* **Unused port cleanup:** Removed the dangling top-level `TxDone` input port for zero compiler warnings under `-Wall`.

## Verification

Simulated with **Icarus Verilog (`iverilog -Wall -g2012`)** and inspected in EPWave. `tb/tb_binary_calc.sv` checks all 32 serial bits MSB-first on `negedge ClkTx` using strict equality (`===`):

| Test Case | Mode | Expected / Received | Status |
| :--- | :--- | :--- | :--- |
| Direct MUL overflow (`0x12 × 0x34`) | `Mode = 0` | `32'h22a83412` | PASS |
| Direct ADD overflow (`0xFF + 0x02`) | `Mode = 0` | `32'h100102ff` | PASS |
| Direct SUB underflow (`0x05 - 0x0A`) | `Mode = 0` | `32'h31fb0a05` | PASS |
| Direct DIV by zero (`0x0A / 0x00`) | `Mode = 0` | `32'h4300000a` | PASS |
| Memory write (`100 × 3`) & readback over overwritten inputs | `Mode = 1` | `32'h222c0364` | PASS |

**Result:** `5 PASSED, 0 FAILED` (zero compiler warnings, completed at `T=13500`).

## How to Run

```bash
iverilog -Wall -g2012 -o binary_calc.out rtl/binary_calc.sv tb/tb_binary_calc.sv
vvp binary_calc.out
gtkwave dump.vcd
```

*(Also runs directly on EDA Playground using Icarus Verilog with `-Wall -g2012`.)*
