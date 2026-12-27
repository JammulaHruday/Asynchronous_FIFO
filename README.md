# Asynchronous FIFO — RTL Design & Verification

## Overview

This project implements and verifies a **parameterized Asynchronous FIFO (First-In-First-Out)** using **Verilog**.

The FIFO uses separate clocks for the write and read operations (`wr_clk` and `rd_clk`), allowing data to be transferred between two different clock domains. The design uses **binary pointers, Gray-code pointers, and two-stage clock-domain synchronization** for safe pointer transfer.

The verification testbench checks overflow, underflow, concurrent read/write operation, different clock speeds, and reset behavior using `+testname` plusarg selection.

---

## ⚙️ FIFO Features

- Parameterized FIFO depth and data width
- Separate write and read clock domains
- Binary read and write pointers
- Binary-to-Gray code conversion
- Gray-code pointer synchronization
- Two-flip-flop clock-domain synchronization
- FIFO full detection (`fifo_full`)
- FIFO empty detection (`fifo_empty`)
- Write overflow detection (`wr_error`)
- Read underflow detection (`rd_error`)
- Pointer wrap-around
- Simultaneous read and write operation
- Different write and read clock speeds (`TP_WRITE = 10`, `TP_READ = 14`)
- Reset operation
- Directed verification testbench
- `$display`-based transaction logging
- Simulation logs and timing waveforms

---

## FIFO Configuration

The FIFO design is parameterized to make the depth and data width configurable.

| Parameter | Description | Simulation Value |
|-----------|-------------|------------------|
| `DEPTH` | Number of entries in the FIFO | `16` |
| `WIDTH` | Width of each FIFO data entry | `8` |
| `PTR_SIZE` | Pointer width derived from FIFO depth | `$clog2(DEPTH)` |
| `TP_WRITE` | Write clock period (testbench) | `10` |
| `TP_READ` | Read clock period (testbench) | `14` |

Therefore, the FIFO used in this project can store **16 entries of 8-bit data**.

---

## 🔌 Interface Signals

### Write Side

| Signal | Direction | Description |
|--------|-----------|-------------|
| `wr_clk` | Input | Write clock |
| `data_i` | Input | Data to be written into the FIFO |
| `wr_valid` | Input | Write request |
| `fifo_full` | Output | Indicates that the FIFO is full |
| `wr_error` | Output | Indicates a write attempt when the FIFO is full |

### Read Side

| Signal | Direction | Description |
|--------|-----------|-------------|
| `rd_clk` | Input | Read clock |
| `rd_valid` | Input | Read request |
| `data_o` | Output | Data read from the FIFO |
| `fifo_empty` | Output | Indicates that the FIFO is empty |
| `rd_error` | Output | Indicates a read attempt when the FIFO is empty |

### Reset

| Signal | Direction | Description |
|--------|-----------|-------------|
| `rst` | Input | Active-high asynchronous reset signal |

---

## 🏗️ FIFO Operation

The asynchronous FIFO contains memory, separate read and write pointers, and synchronization logic between the two clock domains.

```text
                  ASYNCHRONOUS FIFO

 WRITE CLOCK DOMAIN                    READ CLOCK DOMAIN
        │                                      │
        ▼                                      ▼
   wr_bin_ptr                              rd_bin_ptr
        │                                      │
        ▼                                      ▼
 Binary → Gray                             Binary → Gray
  (wr_gray_ptr)                             (rd_gray_ptr)
        │                                      │
        │                                      │
        ▼                                      ▼
  2-FF Synchronizer                      2-FF Synchronizer
(rd_clk_wr_gray_ptr)                   (wr_clk_rd_gray_ptr)
        │                                      │
        └──────────────┐        ┌──────────────┘
                       ▼        ▼
                 FIFO MEMORY (mem)
                       │
                       ▼
                 data_i / data_o
```

The FIFO follows the basic First-In-First-Out principle:

```text
Write:  Data A → Data B → Data C → Data D

Read:   Data A → Data B → Data C → Data D
```

The write and read operations can happen using different clocks.

---

## 1. Write Operation

A write occurs when:

```text
wr_valid  = 1
fifo_full = 0
```

The input data is stored in FIFO memory using the lower bits of the write pointer.

```text
Write Enable (wr_valid)
     │
     ▼
Check fifo_full
     │
     ├── Full → No Write (wr_error = 1)
     │
     └── Not Full
            │
            ▼
        Write Data (mem[wr_bin_ptr] <= data_i)
            │
            ▼
      Update Write Pointer (wr_bin_ptr <= wr_bin_ptr + 1'b1)
```

The write pointer is maintained in binary and Gray-code form.

---

## 2. Read Operation

A read occurs when:

```text
rd_valid   = 1
fifo_empty = 0
```

The data is read from FIFO memory using the lower bits of the read pointer.

```text
Read Enable (rd_valid)
     │
     ▼
Check fifo_empty
     │
     ├── Empty → No Read (rd_error = 1)
     │
     └── Not Empty
            │
            ▼
         Read Data (data_o <= mem[rd_bin_ptr])
            │
            ▼
       Update Read Pointer (rd_bin_ptr <= rd_bin_ptr + 1'b1)
```

The read pointer is also maintained in binary and Gray-code form.

---

## 3. Binary Pointers

The design uses separate binary pointers for writing and reading.

```verilog
reg [PTR_SIZE:0] wr_bin_ptr, rd_bin_ptr;
```

An extra pointer bit is used for wrap-around detection.

The lower pointer bits are used as the FIFO memory address.

```text
Pointer [PTR_SIZE:0]
   │
   ├── Extra MSB [PTR_SIZE]
   │      │
   │      └── Wrap-around / Full detection
   │
   └── Lower bits [PTR_SIZE-1:0]
          │
          └── FIFO memory address
```

---

## 4. Gray-Code Pointers

The binary pointers are converted to Gray code.

```verilog
assign wr_gray_ptr = wr_bin_ptr ^ (wr_bin_ptr >> 1);
assign rd_gray_ptr = rd_bin_ptr ^ (rd_bin_ptr >> 1);
```

The design uses:

```text
wr_gray_ptr
rd_gray_ptr
```

Gray code is used for clock-domain crossing because only one bit changes between adjacent Gray-code values.

---

## 5. Clock-Domain Synchronization

The write and read clocks are independent.

Therefore, a pointer generated in one clock domain cannot be directly used in the other clock domain.

The design synchronizes the Gray-coded pointers using two flip-flop stages.

### Write Pointer → Read Clock Domain

```text
Write Clock Domain

wr_gray_ptr
     │
     ▼
┌──────────────────────┐
│ rd_clk_wr_gray_ptr_t │  (Flip-Flop 1)
└──────────┬───────────┘
           │
           ▼
┌──────────────────────┐
│  rd_clk_wr_gray_ptr  │  (Flip-Flop 2)
└──────────┬───────────┘
           │
           ▼
Read Clock Domain
```

### Read Pointer → Write Clock Domain

```text
Read Clock Domain

rd_gray_ptr
     │
     ▼
┌──────────────────────┐
│ wr_clk_rd_gray_ptr_t │  (Flip-Flop 1)
└──────────┬───────────┘
           │
           ▼
┌──────────────────────┐
│  wr_clk_rd_gray_ptr  │  (Flip-Flop 2)
└──────────┬───────────┘
           │
           ▼
Write Clock Domain
```

This allows the two clock domains to safely receive pointer information from each other.

---

## 6. Full Detection

The FIFO is considered full when the two MSBs of `wr_gray_ptr` and the synchronized `wr_clk_rd_gray_ptr` differ, while all remaining lower bits match.

```verilog
assign fifo_full =
    (wr_clk_rd_gray_ptr[PTR_SIZE-2:0] == wr_gray_ptr[PTR_SIZE-2:0]) &&
    (wr_clk_rd_gray_ptr[PTR_SIZE]     != wr_gray_ptr[PTR_SIZE])     &&
    (wr_clk_rd_gray_ptr[PTR_SIZE-1]   != wr_gray_ptr[PTR_SIZE-1]);
```

When the FIFO becomes full:

```text
fifo_full = 1
```

A further write operation is blocked and `wr_error` indicates an invalid write attempt.

---

## 7. Empty Detection

The FIFO is empty when the read pointer matches the synchronized write pointer.

```verilog
assign fifo_empty = rd_clk_wr_gray_ptr == rd_gray_ptr;
```

When the FIFO is empty:

```text
fifo_empty = 1
```

A further read operation is blocked and `rd_error` indicates an invalid read attempt.

---

## 8. Overflow Detection

A write overflow occurs when a write is attempted while the FIFO is full.

```verilog
assign wr_error = wr_valid && fifo_full;
```

Expected condition:

```text
wr_valid  = 1
fifo_full = 1
     ↓
wr_error  = 1
```

---

## 9. Underflow Detection

A read underflow occurs when a read is attempted while the FIFO is empty.

```verilog
assign rd_error = rd_valid && fifo_empty;
```

Expected condition:

```text
rd_valid   = 1
fifo_empty = 1
     ↓
rd_error   = 1
```

---

# 🧪 Verification

The testbench (`tb_async_fifo_testcases.v`) uses directed test scenarios to verify important asynchronous FIFO operating conditions.

Testcases implemented in `tb_async_fifo_testcases.v`:

1. `test_overflow`
2. `test_underflow`
3. `test_concurrent_wr_rd`

The testbench drives stimulus on `@(negedge)` and monitors outputs after `@(posedge)` + `#1` delay using reusable tasks (`reset_fifo`, `write_fifo`, `read_fifo`).

---

## 1. `test_overflow` — Write Overflow

### Objective

Verify that the FIFO detects an attempt to write when the FIFO is full.

### Test Operation

The testbench writes:

```text
DEPTH + 1
```

values.

For this project:

```text
16 + 1 = 17 writes
```

After the FIFO becomes full, another write is attempted.

Expected condition:

```text
fifo_full = 1
wr_error  = 1
```

### Result

The test verifies the FIFO full condition and write overflow detection.

---

## 2. `test_underflow` — Read Underflow

### Objective

Verify that the FIFO detects an attempt to read when the FIFO is empty.

### Test Operation

The testbench writes `DEPTH` (16) values and then attempts `DEPTH + 1` (17) reads. The final read occurs when there is no valid data available.

Expected condition:

```text
fifo_empty = 1
rd_error   = 1
```

### Result

The test verifies read underflow detection.

---

## 3. `test_concurrent_wr_rd` — Simultaneous Read and Write

### Objective

Verify that read and write operations can occur concurrently across independent clock domains (`TP_WRITE = 10`, `TP_READ = 14`).

### Test Operation

The testbench performs write and read operations in parallel using `fork...join`:

```text
write_fifo(16) ───────────────►
                      FIFO
read_fifo(16)  ◄──────────────
```

### Result

The test verifies FIFO operation while read and write activities occur at the same time.

---

# 📊 Verification Summary

| Testcase | Verification Scenario | Expected Result |
|----------|------------------------|-----------------|
| `test_overflow` | Write when FIFO is full (`DEPTH + 1` writes) | `fifo_full = 1`, `wr_error = 1` |
| `test_underflow` | Read when FIFO is empty (`DEPTH` writes, `DEPTH + 1` reads) | `fifo_empty = 1`, `rd_error = 1` |
| `test_concurrent_wr_rd` | Simultaneous read/write (`fork...join`) | Data transferred concurrently |

---

# 📈 Simulation Results

Simulation logs and timing waveforms can be stored in the repository for each verification scenario.

The simulation results are used to analyze:

- FIFO write operation
- FIFO read operation
- Full condition
- Empty condition
- Write overflow
- Read underflow
- Pointer wrap-around
- Concurrent read/write operation
- Different write/read clock speeds
- Reset behavior

---

# 📁 Repository Structure

```text
Asynchronous_FIFO/
│
├── Design_Code/
│   └── async_fifo.v
│
├── Testbench/
│   └── tb_async_fifo_testcases.v
│
├── Sim_log_files/
│   ├── test_overflow.txt
│   ├── test_underflow.txt
│   └── test_concurrent_wr_rd.txt
│
├── Timing_waves/
│   ├── test_overflow.png
│   ├── test_underflow.png
│   └── test_concurrent_wr_rd.png
│
└── README.md
```

---

# 🛠️ Tools Used

- **Verilog** — RTL design and testbench development
- **QuestaSim / Synopsys VCS** — RTL simulation and waveform analysis
- **Git / GitHub** — Version control and project documentation

---

# ▶️ Running the Simulation

The testbench supports testcase selection using the `testname` plusarg.

### Overflow

```text
+testname=test_overflow
```

### Underflow

```text
+testname=test_underflow
```

### Concurrent Read/Write

```text
+testname=test_concurrent_wr_rd
```

The simulation transcript and timing waveform can then be used to analyze the FIFO behavior for each scenario.

---

# 🔍 Verification Approach

The current verification environment follows a **directed verification approach**.

```text
                    FIFO Verification
                           │
        ┌──────────────────┼──────────────────┐
        │                  │                  │
        ▼                  ▼                  ▼
  Error Tests        Concurrent R/W        Reset Init
        │                  │                  │
  Overflow /         fork...join         reset_fifo()
  Underflow         (TP_W=10, TP_R=14)
```

The testbench uses reusable tasks (`reset_fifo`, `write_fifo`, `read_fifo`) to generate write and read transactions and `$display` logging to observe FIFO behavior.

---

# 🚀 Future Improvements

The current project provides directed functional testing of the asynchronous FIFO. The verification environment can be extended further with:

- Self-checking scoreboard for automatic data comparison
- SystemVerilog Assertions (SVA)
- Functional coverage
- Constrained-random stimulus
- Randomized read/write clock frequencies
- Additional corner-case scenarios (`basic`, `wrap`, `write_fast`, `read_fast`, `reset`)
- Monitor and checker components
- UVM-based verification environment

These improvements can extend the project from a directed verification environment toward a more advanced reusable verification environment.

---

# 👨‍💻 Author

## Jammula Hruday

**Electronics and Communication Engineering | RTL Design & Verification | VLSI**

[GitHub](https://github.com/JammulaHruday) • [LinkedIn](https://www.linkedin.com/in/jammulahruday) • [Email](mailto:jammulahruday@gmail.com)

---

## ⭐ Project Highlights

This project demonstrates practical experience with:

- Asynchronous FIFO architecture
- Parameterized RTL design
- Verilog
- Binary and Gray-code pointers
- Clock-domain crossing
- Two-flop pointer synchronization
- FIFO full and empty detection
- Overflow and underflow detection
- Pointer wrap-around
- Concurrent read/write verification
- Different clock-domain speeds
- Directed testbench development
- QuestaSim / Synopsys VCS simulation
- Timing waveform analysis
- GitHub-based project documentation
