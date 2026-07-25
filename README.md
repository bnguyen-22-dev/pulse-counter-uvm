# Pulse Counter UVM Verification

A SystemVerilog UVM verification environment for an integrated pulse counter peripheral featuring directed and constrained-random testing, automated register checking, and a transaction-level golden model.

---

# Overview

This project presents a **SystemVerilog UVM (Universal Verification Methodology)** environment developed to functionally verify an integrated **pulse counter peripheral**.

The Design Under Test (DUT) contains two internal RTL blocks:

- A register block
- A 3-bit pulse counter

The register block provides software-visible control and status registers. The counter increments in response to pulse-enable writes, supports a stored count-clear control, and reports a sticky overflow condition.

The DUT is verified as one integrated block through its external register interface. The verification environment generates directed and constrained-random register transactions, monitors DUT activity, and automatically checks read data using a golden reference model in the scoreboard.

Although the project is relatively straightforward, three areas required careful analysis:

- Understanding the cycle-level behavior of the stored `count_clr` signal
- Constructing a scoreboard model that predicts hidden DUT state using only externally observed transactions
- Selecting the correct UVM architecture for two interacting internal submodules

| Attribute | Value |
|-----------|-------|
| **Language** | SystemVerilog |
| **Methodology** | UVM 1.2 |
| **DUT Type** | Memory-mapped pulse counter peripheral |
| **Counter Width** | 3 bits |
| **Register Address Width** | 10 bits |
| **Register Data Width** | 32 bits |
| **Verification Style** | Directed Testing, Constrained-Random, Self-checking Scoreboard |

---

# Project Structure

```text
pulse_counter/
│
├── docs/
│   ├── verification_plan.md
│   └── images/
│       ├── pulse_counter_architecture.png
│       ├── TB_Architecture.png
│       └── pulse_counter_waveform.png
│
├── rtl/
│   ├── counter.sv
│   ├── register.sv
│   └── pulse_counter.sv
│
├── tb/
│   └── pulse_counter_uvm_tb.sv
│
└── README.md
```

---

# Design Overview

The DUT integrates a register block with a 3-bit counter.

<p align="center">
    <img src="docs/images/DUT_Architecture.png" width="950">
</p>

<p align="center">
<b>Figure 1.</b> DUT Architecture.
</p>

The testbench does not directly drive the internal `pulse_en`, `count_clr`, `count`, or `overflow` signals. Instead, it verifies their behavior through register writes and readback.

---

# Register Map

## Control Register

```text
Address: 0x000
```

| Bits | Field | Access | Description |
|------|-------|--------|-------------|
| `[0]` | `pulse_en` | Write | Writing `1` generates one count pulse |
| `[1]` | `count_clr` | Read/Write | Writing `1` asserts the stored count-clear control |
| `[31:2]` | Reserved | — | Ignored on write and read as zero |

Control-register read value:

```systemverilog
rdata = {30'h0, count_clr, 1'b0};
```

The `pulse_en` bit is not stored and therefore always reads as zero.

## Status Register

```text
Address: 0x004
```

| Bits | Field | Access | Description |
|------|-------|--------|-------------|
| `[2:0]` | `count` | Read | Current 3-bit counter value |
| `[3]` | `overflow` | Read/W0C | Sticky overflow status |
| `[31:4]` | Reserved | — | Ignored on write and read as zero |

Status-register read value:

```systemverilog
rdata = {28'h0, overflow_status, count};
```

The current RTL implements **write-zero-to-clear** behavior for the overflow bit.

---

# Supported Features

### Register Operations

- Control-register write
- Control-register read
- Status-register write
- Status-register read
- Unmapped-address read and write handling

### Counter Behavior

- Single pulse increment
- Multiple pulse increment
- Counter hold during idle cycles
- Counter clear
- Count-clear hold
- Count-clear release
- Counter rollover from 7 to 0

### Overflow Behavior

- Overflow detection
- Sticky overflow status
- Overflow clear
- Overflow reassertion after clear

### Verification Features

- Directed sequences
- Constrained-random regression
- Active driver and passive monitor
- Automatic scoreboard checking
- Golden reference model
- Valid, invalid, corner-address, and reserved-bit testing

---

# Design Features Verified

The verification environment exercises:

- Active-low asynchronous reset
- Control-register writes
- Control-register readback
- Status-register readback
- Counter values from 0 through 7
- Counter hold behavior
- Count-clear assertion
- Count-clear persistence
- Count-clear release
- Counter overflow
- Sticky overflow status
- Write-zero-to-clear overflow behavior
- Reserved control and status bits
- Unmapped read and write addresses
- Back-to-back register accesses
- Randomized register traffic

---

# UVM Testbench Architecture

The verification environment follows a standard single-agent UVM structure.

<p align="center">
    <img src="docs/images/TB_Pulse_counter.png" width="950">
</p>

<p align="center">
<b>Figure 2.</b> UVM Testbench Architecture in this project.
</p>



## Architecture Decision: Why No Virtual Sequencer?

The initial testbench plan considered creating separate interfaces, agents, and sequencers for the internal register and counter modules, then coordinating them with a virtual sequencer.

After analyzing the RTL architecture, this approach was rejected.

The register and counter are not independently controlled from outside the DUT:

```text
External register write
        │
        ▼
Register block
   ├── pulse_en ─────► Counter
   └── count_clr ────► Counter

Counter
   ├── count ────────► Register block
   └── overflow ─────► Register block
```

The counter input signals are generated by the register block, while the counter outputs feed back into the register block. These two submodule interfaces are therefore part of one internal functional path rather than two independent top-level interfaces.

Driving the internal counter interface from a second active UVM agent would either:

- Bypass the intended register-controlled behavior
- Introduce multiple drivers on internal DUT signals
- Verify the submodules independently instead of verifying the integrated DUT behavior

A virtual sequencer is useful when a testbench contains multiple independent active sequencers that must be coordinated. In this DUT, all legal stimulus enters through one external register interface, so one active agent and one sequencer are sufficient.

This architecture preserves the actual software-visible behavior of the peripheral and verifies the interaction between the register and counter blocks through the DUT's public interface.

---

## Components

| Component | Description |
|-----------|-------------|
| **Transaction** | Defines reset, read, write, and idle operations together with address, write data, read data, and idle-cycle information. |
| **Sequence** | Generates directed and constrained-random register transactions. |
| **Sequencer** | Supplies sequence items to the driver. |
| **Driver** | Converts transaction-level operations into pin-level register interface activity. |
| **Monitor** | Passively observes reset, write, and read operations and reconstructs transactions. |
| **Scoreboard** | Maintains the expected count, clear, and overflow state and compares predicted read data against DUT `rdata`. |
| **Agent** | Groups the driver, monitor, and sequencer. |
| **Environment** | Instantiates and connects the agent and scoreboard. |
| **Test** | Creates and executes all verification sequences. |

---

# Verification Strategy

The verification environment combines **directed testing** with **constrained-random testing**.

```text
Sequence
   │
   ▼
Sequencer
   │
   ▼
Driver
   │
   ▼
DUT inputs
   │
   ▼
Internal DUT state changes
   │
   ▼
Monitor observes register activity and rdata
   │
   ▼
Scoreboard updates or compares the golden model
```

The scoreboard handles transactions as follows:

- Reset transactions clear the golden model.
- Write transactions update the expected internal state.
- Read transactions generate the expected register value and compare it against DUT `rdata`.
- Idle cycles are not sent to the scoreboard because no externally visible transaction occurs.

```text
Driver     → drives
Monitor    → observes
Scoreboard → predicts and compares
```

---

# Verification Sequences

## Basic Functional Tests

| Test | Description |
|------|-------------|
| Reset Test | Verify count, clear state, and overflow return to zero |
| Single Pulse Test | Verify one control-register pulse increments the counter once |
| Multiple Pulse Test | Verify pulse counts from 1 through 7 |
| Counter Hold Test | Verify count remains unchanged during idle cycles |

## Count-Clear Tests

| Test | Description |
|------|-------------|
| Count Clear Test | Verify writing control bit 1 clears the counter |
| Count Clear Hold Test | Verify the counter remains zero while clear is stored high |
| Count Clear Release Test | Verify counting resumes after writing control bit 1 back to zero |

## Overflow Tests

| Test | Description |
|------|-------------|
| Overflow Test | Verify the eighth pulse rolls count from 7 to 0 and sets overflow |
| Overflow Sticky Test | Verify overflow remains asserted during idle cycles and later counting |
| Overflow Clear Test | Verify writing zero to status bit 3 clears overflow |
| Overflow Reassert Test | Verify overflow can be set again after being cleared |

## Register Tests

| Test | Description |
|------|-------------|
| Control Register Read Test | Verify count-clear readback and pulse bit behavior |
| Status Register Read Test | Verify count and overflow readback |
| Reserved Control Bits Test | Verify reserved control bits do not affect DUT state |
| Reserved Status Bits Test | Verify reserved status bits do not affect DUT state |

## Robustness Tests

| Test | Description |
|------|-------------|
| Invalid Write Test | Verify unmapped writes do not change valid register state |
| Invalid Read Test | Verify unmapped reads return zero |
| Corner Address Test | Verify valid addresses and maximum 10-bit address |
| Corner Data Test | Verify important data combinations |
| Back-to-Back Test | Verify consecutive read and write combinations |

## Random Regression

| Test | Description |
|------|-------------|
| Random Regression | Randomized read and write operations across valid and unmapped addresses with randomized write data |

---

# Scoreboard Methodology

The scoreboard implements a transaction-level golden model for the integrated peripheral.

Unlike a RAM scoreboard, this model does not maintain a memory array. Instead, it tracks the software-visible state required to predict register read data.

```systemverilog
bit [2:0]  exp_count;
bit        exp_count_clr;
bit        exp_overflow;
bit [31:0] exp_rdata;
```

The scoreboard does not directly compare internal RTL signals such as `count`, `count_clr`, or `overflow`, because they are not outputs of the integrated DUT.

Instead, the golden model uses monitored writes to predict the internal state and constructs the expected `rdata` when a read occurs.

## Reset Transactions

Upon reset:

```systemverilog
exp_count     = 3'b000;
exp_count_clr = 1'b0;
exp_overflow  = 1'b0;
```

Subsequent control- and status-register reads should both return zero.

## Control-Register Writes

A control-register write affects the expected model as follows:

- The previously stored `exp_count_clr` affects the counter on the current edge.
- If clear is not active and bit 0 is set, the expected count increments.
- If the expected count is 7 and another pulse occurs, the count rolls to 0 and overflow becomes 1.
- The new value of bit 1 is then stored into `exp_count_clr`.

The order is important because both the counter and clear register use nonblocking assignments in the RTL.

## Status-Register Writes

A write to the status register does not modify the count.

For the current RTL:

```text
wdata[3] = 0 → clear overflow
wdata[3] = 1 → preserve overflow
```

Writes to reserved bits do not change the model.

## Read Transactions

For a control-register read:

```systemverilog
exp_rdata = {30'b0, exp_count_clr, 1'b0};
```

For a status-register read:

```systemverilog
exp_rdata = {28'b0, exp_overflow, exp_count};
```

For an unmapped address:

```systemverilog
exp_rdata = 32'h0000_0000;
```

The expected value is then compared against the monitored DUT output.

---

# Verification Challenges

## Understanding Stored `count_clr` Behavior

The main DUT-analysis challenge was understanding that `count_clr` is not a one-cycle pulse.

The register logic stores the value:

```systemverilog
assign count_clr_pre = wrenAddr ? wdata[1] : clr;
```

Writing:

```systemverilog
wdata = 32'h0000_0002;
```

sets `count_clr` to 1 and keeps it asserted until software writes bit 1 back to zero.

While `count_clr` remains high, the counter stays at zero.

The counter and register also update on the same rising edge using nonblocking assignments. The counter therefore observes the previously stored `count_clr` value on the current edge, while the new value becomes visible afterward.

This behavior required the sequences and scoreboard to model the clear timing carefully.

## Constructing the Golden Model

The integrated DUT exposes only one data output:

```systemverilog
rdata
```

The internal values:

```text
count
count_clr
overflow
pulse_en
```

are not directly visible to the testbench.

The scoreboard must therefore:

1. Observe register writes.
2. Predict how those writes change internal state.
3. Store the expected count, clear, and overflow values.
4. Construct the expected register read value.
5. Compare that value against DUT `rdata`.

This reinforces the difference between golden-model state and the actual externally compared output.

## Choosing the Correct Testbench Architecture

The project initially appeared suitable for a virtual sequencer because the DUT contains two submodules.

However, UVM architecture should be based on independently driven external interfaces, not the number of internal RTL blocks.

Since the register and counter interfaces interact directly and all external stimulus enters through one register interface, separate active agents would not represent the real DUT usage.

Using one agent verifies the integrated data flow:

```text
Register write
    ↓
Internal pulse or clear
    ↓
Counter state update
    ↓
Status-register readback
    ↓
Scoreboard comparison
```

This was an important architecture lesson from the project.

## Driver and Monitor Timing

The DUT updates sequential state at the positive edge of the clock.

To reduce race conditions:

- The driver prepares signals on the negative edge.
- The DUT samples them on the next positive edge.
- The monitor samples completed operations at the positive edge after output settling.

## State Retention During Idle Cycles

Idle transactions verify that the DUT retains state when no register access occurs.

For example:

```text
Generate four pulses
Read SR → count = 4
Idle for five cycles
Read SR → count must still equal 4
```

Idle cycles are also useful for checking count-clear persistence and sticky overflow behavior.

---

# Functional Verification Coverage

The implemented tests exercise:

- Reset behavior
- Single pulse increment
- Multiple pulse increment
- Count values from 0 through 7
- Counter hold
- Count-clear assertion
- Count-clear hold
- Count-clear release
- Counter rollover
- Overflow assertion
- Sticky overflow
- Overflow clear
- Overflow reassertion
- Control-register readback
- Status-register readback
- Reserved-bit behavior
- Valid addresses
- Unmapped addresses
- Maximum 10-bit address
- Back-to-back operations
- Constrained-random regression

---

# Verification Results

The project is designed as a self-checking UVM environment in which all register reads are automatically validated by the scoreboard.

| Test | Expected Result |
|------|-----------------|
| Reset Test | CR and SR both return zero |
| Single Pulse Test | Count becomes 1 |
| Multiple Pulse Test | Count matches generated pulse count |
| Counter Hold Test | Count remains unchanged |
| Count Clear Test | Count becomes zero and clear reads high |
| Count Clear Release Test | Counting resumes after release |
| Overflow Test | Count rolls to zero and overflow sets |
| Overflow Sticky Test | Overflow remains asserted |
| Overflow Clear Test | Overflow clears after W0C write |
| Invalid Read Test | `rdata` returns zero |
| Invalid Write Test | Valid register state remains unchanged |
| Random Regression | All scoreboard comparisons match DUT behavior |

Final pass/fail results can be added after the full regression completes.

---

# Lessons Learned

Through this project, I gained practical experience with:

- Verifying a multi-module DUT as one integrated peripheral
- Determining when a virtual sequencer is and is not appropriate
- Choosing UVM architecture based on independent interfaces rather than RTL hierarchy
- Modeling memory-mapped control and status registers
- Writing reusable sequence helper tasks
- Creating directed and constrained-random register sequences
- Driving transactions before the DUT sampling edge
- Monitoring completed register operations
- Using idle cycles for state-retention testing
- Constructing a transaction-level golden model
- Predicting hidden DUT state from observable operations
- Comparing only externally visible DUT behavior
- Understanding nonblocking-assignment timing between connected RTL modules
- Distinguishing stored control fields from one-cycle pulse fields

The most important lesson from this project was that a scoreboard does not need direct access to every internal DUT signal.

By tracking expected internal state from monitored transactions, the scoreboard can predict the externally visible register output and verify the complete integrated DUT through its public interface.

The project also reinforced that a virtual sequencer should not be added simply because a DUT contains multiple internal modules. It is most useful when multiple independent active interfaces must be coordinated.

---

# Future Improvements

Potential improvements include:

- Functional coverage collection
- Coverage-driven constrained-random testing
- SystemVerilog Assertions
- Interface clocking blocks
- UVM Register Abstraction Layer support
- Separate unit-level verification of the counter and register blocks
- Additional reset timing tests
- Random reset insertion
- Additional simultaneous control-bit testing
- Automated regression scripts
- Code coverage and functional coverage closure

---

# Tools

- SystemVerilog
- Universal Verification Methodology (UVM 1.2)
- AMD Xilinx Vivado Simulator
- VS Code
- Git
- GitHub
