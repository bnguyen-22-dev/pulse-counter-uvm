# Pulse Counter Verification Plan

## Overview

This document describes the functional verification strategy for the integrated pulse counter DUT. The DUT consists of:

* Register read and write interface
* 3-bit pulse counter
* Counter clear control logic
* Counter overflow detection logic
* Sticky overflow status register
* Control and status register readback logic

Supported features:

* Active-low asynchronous reset
* Control register write transactions
* Control register read transactions
* Status register read transactions
* Pulse-based counter increment
* Counter clear control
* 3-bit count values from 0 through 7
* Counter overflow detection
* Sticky overflow status
* Write-zero-to-clear overflow behavior
* Reserved-bit handling
* Unmapped-address handling

---

# Register Map

| Register         | Address | Bits   | Field          | Access | Description                                      |
| ---------------- | ------- | ------ | -------------- | ------ | ------------------------------------------------ |
| Control Register | `0x000` | `[0]`  | `pulse_en`     | Write  | Writing `1` generates one counter-enable pulse   |
| Control Register | `0x000` | `[1]`  | `count_clr`    | R/W    | Writing `1` clears and holds the counter at zero |
| Control Register | `0x000` | `[31:2]` | Reserved     | —      | Ignored on write and read as zero                |
| Status Register  | `0x004` | `[2:0]` | `count`       | Read   | Current 3-bit counter value                      |
| Status Register  | `0x004` | `[3]`   | `overflow`    | R/W0C  | Sticky overflow status; write `0` to clear       |
| Status Register  | `0x004` | `[31:4]` | Reserved     | —      | Ignored on write and read as zero                |

Control register read value:

```systemverilog
rdata = {30'h0, count_clr, 1'b0};
```

Status register read value:

```systemverilog
rdata = {28'h0, overflow_status, count};
```

---

# Verification Objectives

The verification environment shall verify:

1. Correct asynchronous reset behavior.
2. Correct control register write behavior.
3. Correct control register readback.
4. Correct status register readback.
5. Correct single-pulse counter increment.
6. Correct multiple-pulse counter increment.
7. Correct counter hold behavior when no pulse is generated.
8. Correct counter clear behavior.
9. Correct counter clear hold and release behavior.
10. Correct overflow detection when the counter increments beyond 7.
11. Correct counter rollover from 7 to 0.
12. Correct sticky overflow behavior.
13. Correct write-zero-to-clear overflow behavior.
14. Correct reserved-bit behavior.
15. Correct handling of unmapped addresses.
16. Correct operation for back-to-back register accesses.
17. Robust operation under randomized transactions.

---

# Functional Test Matrix

| Test Name                    | Description                                                     |
| ---------------------------- | --------------------------------------------------------------- |
| reset_test                   | Verify reset clears count, clear state, and overflow status     |
| single_pulse_test            | Verify one pulse increments the counter once                    |
| multiple_pulse_test          | Verify multiple pulses increment the counter correctly          |
| counter_hold_test            | Verify count remains stable when no pulse is generated           |
| count_clear_test             | Verify count clear resets the counter to zero                    |
| count_clear_hold_test        | Verify the counter remains zero while clear is asserted          |
| count_clear_release_test     | Verify counting resumes after clear is released                  |
| overflow_test                | Verify the eighth pulse causes rollover and overflow             |
| overflow_sticky_test         | Verify overflow remains asserted until explicitly cleared       |
| overflow_clear_test          | Verify writing zero to status bit 3 clears overflow              |
| overflow_reassert_test       | Verify overflow can be set again after being cleared             |
| control_register_read_test   | Verify control register readback                                 |
| status_register_read_test    | Verify count and overflow status readback                        |
| reserved_control_bits_test   | Verify reserved control bits do not affect DUT behavior          |
| reserved_status_bits_test    | Verify reserved status bits do not affect DUT behavior           |
| invalid_write_test           | Verify writes to unmapped addresses are ignored                  |
| invalid_read_test            | Verify reads from unmapped addresses return zero                 |
| corner_address_test          | Verify addresses `0x000`, `0x004`, and unmapped boundaries       |
| corner_data_test             | Verify important control and status write values                 |
| back_to_back_test            | Verify consecutive register operations without extra idle cycles|
| random_regression            | Verify randomized legal and unmapped register transactions       |

---

# Verification Detail Table

| Category        | Test Name                    | Configuration                         | Randomized Fields              | Expected Checks                                      |
| --------------- | ---------------------------- | ------------------------------------- | ------------------------------ | ---------------------------------------------------- |
| Reset           | `reset_test`                 | Assert active-low reset               | None                           | Count, clear state, overflow, and read data reset     |
| Counter         | `single_pulse_test`          | One write of `0x1` to `0x000`         | None                           | Count becomes 1, overflow remains 0                  |
| Counter         | `multiple_pulse_test`        | 1 to 7 pulse writes                   | Number of pulses               | Count equals number of pulses                        |
| Counter         | `counter_hold_test`          | Idle cycles after counting            | Idle cycle count               | Count remains unchanged                              |
| Clear Control   | `count_clear_test`           | Write `0x2` to `0x000`                | Initial count                  | Count becomes 0, clear bit reads as 1                |
| Clear Control   | `count_clear_hold_test`      | Hold clear asserted for several cycles| Hold duration                  | Count remains 0                                      |
| Clear Control   | `count_clear_release_test`   | Write `0x0`, then generate pulse       | None                           | Clear deasserts and count increments                 |
| Overflow        | `overflow_test`              | Generate eight pulses                 | None                           | Count rolls from 7 to 0 and overflow sets            |
| Overflow        | `overflow_sticky_test`       | Wait or count after overflow          | Additional pulses, idle cycles | Overflow remains set                                 |
| Overflow        | `overflow_clear_test`        | Write `0x0` to `0x004`                | None                           | Overflow clears                                      |
| Overflow        | `overflow_reassert_test`     | Clear, then generate another overflow | None                           | Overflow sets again                                  |
| Register Read   | `control_register_read_test` | Read `0x000`                          | Clear state                    | Bit 1 matches clear state; all other bits read zero  |
| Register Read   | `status_register_read_test`  | Read `0x004`                          | Count value                    | Bits `[2:0]` match count and bit 3 matches overflow  |
| Reserved Bits   | `reserved_control_bits_test` | Write control bits `[31:2]`            | Reserved data                  | Counter and overflow remain unchanged                |
| Reserved Bits   | `reserved_status_bits_test`  | Write status bits `[31:4]`             | Reserved data                  | Count remains unchanged; reserved bits read zero     |
| Address         | `invalid_write_test`         | Write to unmapped address             | Address, data                  | DUT state remains unchanged                          |
| Address         | `invalid_read_test`          | Read from unmapped address            | Address                        | `rdata = 0`                                          |
| Address         | `corner_address_test`        | Addresses `0x000`, `0x004`, `0x3FF`   | None                           | Valid addresses operate; unmapped address returns 0  |
| Data            | `corner_data_test`           | `0x0`, `0x1`, `0x2`, `0x3`, all ones | None                           | Only defined control bits affect DUT behavior        |
| Access Timing   | `back_to_back_test`          | Consecutive reads and writes          | Operation order                | Every access is handled correctly                    |
| Regression      | `random_regression`          | Random register operations            | Address, data, operation       | Scoreboard matches DUT behavior                      |

---

# Directed Test Details

## Reset Test

Operations:

1. Generate a nonzero count.
2. Optionally create an overflow condition.
3. Assert `rst_n = 0`.
4. Release reset.
5. Read the control and status registers.

Expected results:

* Count returns to `0`.
* Count clear returns to `0`.
* Overflow status returns to `0`.
* Control register reads `0x00000000`.
* Status register reads `0x00000000`.

---

## Single Pulse Test

Operations:

1. Reset the DUT.
2. Write `0x00000001` to address `0x000`.
3. Read address `0x004`.

Expected result:

```text
count    = 1
overflow = 0
rdata    = 0x00000001
```

---

## Multiple Pulse Test

Operations:

1. Reset the DUT.
2. Generate between one and seven pulse writes.
3. Read the status register.

Expected result:

```text
count = number of generated pulses
overflow = 0
```

---

## Counter Hold Test

Operations:

1. Reset the DUT.
2. Generate several pulse writes.
3. Leave `wr_en` and `rd_en` low for multiple clock cycles.
4. Read the status register.

Expected result:

* Count remains unchanged during idle cycles.
* Overflow remains unchanged.

---

## Count Clear Test

Operations:

1. Reset the DUT.
2. Generate a nonzero count.
3. Write `0x00000002` to address `0x000`.
4. Read the control register.
5. Read the status register.

Expected results:

```text
count_clr = 1
count     = 0
```

---

## Count Clear Hold Test

Operations:

1. Assert count clear by writing `0x2` to the control register.
2. Wait for several clock cycles.
3. Read the status register.

Expected result:

* Count remains at `0` while clear is asserted.

---

## Count Clear Release Test

Operations:

1. Write `0x2` to the control register.
2. Write `0x0` to release clear.
3. Write `0x1` to generate one pulse.
4. Read the status register.

Expected results:

```text
count_clr = 0
count     = 1
```

---

## Overflow Test

Operations:

1. Reset the DUT.
2. Generate seven pulse writes.
3. Read the status register.
4. Generate one additional pulse.
5. Read the status register again.

Expected result before the eighth pulse:

```text
count    = 7
overflow = 0
```

Expected result after the eighth pulse:

```text
count    = 0
overflow = 1
```

---

## Overflow Sticky Test

Operations:

1. Cause an overflow.
2. Wait for several clock cycles.
3. Generate additional pulses.
4. Read the status register.

Expected result:

* Overflow remains `1` until explicitly cleared.
* Counter continues operating after rollover.

---

## Overflow Clear Test

Operations:

1. Cause an overflow.
2. Write `0x00000000` to address `0x004`.
3. Read the status register.

Expected result:

```text
overflow = 0
```

The current RTL implements write-zero-to-clear behavior.

---

## Invalid Address Tests

Valid addresses are:

```text
0x000
0x004
```

All other addresses are unmapped.

For invalid writes:

* Count remains unchanged.
* Count clear remains unchanged.
* Overflow remains unchanged.

For invalid reads:

```text
rdata = 0x00000000
```

Suggested invalid addresses:

```text
0x001
0x008
0x07F
0x080
0x3FF
```

---

## Back-to-Back Test

Verify these consecutive operation combinations:

```text
write → write
write → read
read  → write
read  → read
```

Expected result:

* Each operation is processed correctly.
* No transaction is lost.
* Read data reflects the correct DUT state.

---

# Random Regression

The random regression sequence shall randomize:

* Read or write operation
* Valid or unmapped address
* Full 32-bit write data
* Number of consecutive operations
* Number of idle cycles between operations

Suggested operation distribution:

```systemverilog
op_mode dist {
    read_mode  := 50,
    write_mode := 50
};
```

Suggested address distribution:

```systemverilog
addr dist {
    10'h000 := 40,
    10'h004 := 40,
    [10'h005:10'h3FF] := 20
};
```

Reset transactions may be added after the scoreboard correctly supports asynchronous reset handling.

---

# Scoreboard Reference Model

The scoreboard shall maintain:

```systemverilog
bit [2:0] expected_count;
bit       expected_count_clr;
bit       expected_overflow;
```

The scoreboard shall:

1. Clear all reference-model state on reset.
2. Increment the expected count on valid pulse writes.
3. Clear the expected count when count clear is asserted.
4. Roll the expected count from 7 to 0 on overflow.
5. Set expected overflow when rollover occurs.
6. Preserve expected overflow until a valid clear operation.
7. Compare control register read data against the expected clear state.
8. Compare status register read data against the expected count and overflow.
9. Confirm that invalid writes do not change the reference state.
10. Confirm that invalid reads return zero.

---

# Functional Coverage

| Feature                           | Coverage Goal |
| --------------------------------- | ------------- |
| Reset                             | ✓             |
| Single pulse                      | ✓             |
| Multiple pulses                   | ✓             |
| Counter values 0 through 7        | ✓             |
| Counter hold                      | ✓             |
| Count clear asserted              | ✓             |
| Count clear released              | ✓             |
| Count clear hold                  | ✓             |
| Counter rollover                  | ✓             |
| Overflow asserted                 | ✓             |
| Overflow sticky behavior          | ✓             |
| Overflow cleared                  | ✓             |
| Overflow reasserted               | ✓             |
| Control register read             | ✓             |
| Status register read              | ✓             |
| Address `0x000`                   | ✓             |
| Address `0x004`                   | ✓             |
| Unmapped address                  | ✓             |
| Minimum address `0x000`           | ✓             |
| Maximum address `0x3FF`           | ✓             |
| Reserved control bits             | ✓             |
| Reserved status bits              | ✓             |
| Back-to-back reads                | ✓             |
| Back-to-back writes               | ✓             |
| Write followed by read            | ✓             |
| Read followed by write            | ✓             |
| Random regression                 | ✓             |

---

# Coverage Crosses

Recommended cross coverage:

| Cross                           | Purpose                                             |
| ------------------------------- | --------------------------------------------------- |
| Operation × Address             | Verify reads and writes to valid and invalid addresses |
| Count × Overflow                | Verify all count values with overflow states        |
| Count Clear × Count             | Verify count behavior while clear is asserted       |
| Address × Validity              | Verify valid and unmapped address classification    |
| Write Data × Control Register   | Verify meaningful and reserved control bit writes   |

---


# Completion Criteria

Verification is considered complete when:

1. All directed tests pass.
2. Random regression completes without scoreboard mismatches.
3. All count values from 0 through 7 are covered.
4. Counter clear assertion and release are covered.
5. Overflow set, sticky, clear, and reassert behavior are covered.
6. Valid and unmapped register addresses are covered.
7. Reserved-bit behavior is covered.
8. Back-to-back register accesses are covered.
9. All enabled assertions pass.
10. No unexpected UVM errors or fatal messages are reported.
