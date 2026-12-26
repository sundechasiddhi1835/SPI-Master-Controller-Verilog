# SPI Master Controller with FIFO Buffering

## Project Overview

This project implements a Verilog-based SPI (Serial Peripheral Interface) Master Controller integrated with synchronous Transmit (TX) and Receive (RX) FIFO buffers.

The design supports all four SPI operating modes through configurable Clock Polarity (CPOL) and Clock Phase (CPHA). It provides serial data transmission and reception with configurable clock division and buffered data handling.

The project was developed and verified using Icarus Verilog and GTKWave.

## Key Features

- SPI Master Controller supporting all four SPI modes (Mode 0, Mode 1, Mode 2 and Mode 3).
- Configurable 16-bit clock divider.
- 8-bit serial data transmission and reception.
- Synchronous TX FIFO and RX FIFO.
- FIFO data width: 8 bits.
- FIFO depth: 16 entries.
- Serial interface signals: MOSI, MISO, SCLK and active-low CS.
- Status signals including busy, done and ready.
- Reset handling and recovery during active transfers.

## System Architecture

The design consists of three main modules:

1. **SPI Master Controller:** Controls SPI communication, clock generation, data shifting and transfer sequencing.
2. **TX FIFO:** Temporarily stores outgoing data before serial transmission.
3. **RX FIFO:** Stores received serial data for later retrieval.

An independent SPI slave model is used in the testbench to verify bidirectional communication.

## Project Directory Structure

```text
SPI_Master_Controller_Project/
|
|-- RTL/
|   |-- spi_master.v
|   |-- sync_fifo.v
|
|-- TESTBENCH/
|   |-- spi_master_tb.v
|   |-- spi_master_stress_tb.v
|   |-- sync_fifo_tb.v
|   |-- sync_fifo_stress_tb.v
|
|-- SIMULATION/
|   |-- Simulation executable files (.vvp)
|   |-- Waveform files (.vcd)
|
|-- reports/
|   |-- README.md
|   |-- SPI_Master_Technical_Report.md
```

## Tools and Technologies

- Verilog HDL
- Icarus Verilog 12.0
- GTKWave
- Windows Command Prompt
- Notepad

## Verification and Testing

Four independent testbenches were developed and executed successfully.

| Testbench | Verification |
|---|---|
| sync_fifo_tb.v | FIFO functional verification |
| sync_fifo_stress_tb.v | FIFO stress verification |
| spi_master_tb.v | SPI functional verification |
| spi_master_stress_tb.v | SPI stress verification |

### SPI Verification

All four SPI modes were tested successfully:

| SPI Mode | Clock Divider | Master Data | Slave Response |
|---|---:|---|---|
| Mode 0 | 1 | A5 | 3C |
| Mode 1 | 2 | 3C | C3 |
| Mode 2 | 4 | 96 | 69 |
| Mode 3 | 3 | 5A | A6 |

Additional tests covered:
- Consecutive SPI transfers.
- FIFO data ordering.
- FIFO overflow and underflow conditions.
- FIFO pointer wraparound.
- Simultaneous FIFO read and write.
- Reset during an active SPI transfer.
- Recovery and subsequent successful communication.

**Final verification result:** All four functional and stress testbenches passed.

## Waveform Analysis

GTKWave was used to inspect simulation waveforms and internal signals, including:

- SPI clock (SCLK).
- MOSI and MISO.
- Chip select (CS).
- TX and RX shift registers.
- Bit counter.
- Clock divider counter.
- FIFO status and data signals.

Waveform inspection helped verify serial communication behaviour and internal data movement.

## Project Outcome

The project demonstrates the design and simulation-based verification of an SPI Master Controller with FIFO buffering. It covers serial communication, configurable SPI timing, synchronous FIFO design, functional testing and stress verification.

## Limitations

- The design was verified through RTL simulation.
- No physical FPGA hardware implementation was performed.
- No physical hardware validation or ASIC fabrication was performed.

## Conclusion

The SPI Master Controller with FIFO Buffering was successfully designed and verified using Verilog HDL. All four SPI modes and the associated FIFO functional and stress tests passed, demonstrating the intended behaviour of the simulated design.