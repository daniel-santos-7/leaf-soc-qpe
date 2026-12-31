# :leaves: Leaf SoC

Leaf SoC is a compact and efficient 32-bit *System-on-Chip* based on the RISC-V architecture. It is designed for embedded applications, IoT (Internet of Things), and academic research, providing a balanced platform between resource economy and functional completeness.

This repository carries the SoC together with a **QPE** (Quantum Pulse Extension): the CPU drives a DDS waveform generator that emits Gaussian, DRAG-corrected I/Q pulses for qubit control.

## :star: Features

- **Leaf Processor:** 32-bit RISC-V core (RV32I) with a 3-stage pipeline.
- **Wishbone B4 Bus:** Crossbar interconnect; instruction fetch and data accesses run in parallel.
- **Memory System:** Boot ROM and two dual-port RAMs: RAM0 (1 KB) and RAM1 (32 KB).
- **Standard Peripherals:** UART and an 8-pin GPIO with edge interrupts.
- **Pulse Generator:** DDS signal generator with Gaussian envelopes and DRAG correction, reachable as a coprocessor or as a memory-mapped peripheral.
- **XIP:** Execute-in-place from an external SPI NOR flash.
- **Debug Bridge:** SPI slave that reads and writes the data bus and holds the CPU in reset.
- **FPGA Friendly:** Synthesizable VHDL-93.

## :books: Documentation

| Document | Contents |
|----------|----------|
| [Overview](docs/README.md#overview) | Blocks and generics of `leaf_soc` |
| [Pins](docs/README.md#pins) | Ports of `leaf_soc` and pads |
| [System Controller](docs/README.md#system-controller) | Clock and resets |
| [Memory](docs/README.md#memory) | Memory map, optional RAMs, linking, boot ROM, macro-based RAM |
| [Bus & Interconnect](docs/README.md#bus--interconnect) | Crossbar, responses, errors and stalls |
| [GPIO](docs/README.md#gpio) | Registers, pins and interrupt |
| [Pulse Generator](docs/README.md#pulse-generator-qpe) | COP and MMIO interfaces, registers, APIs, DAC port |
| [SPI Pins](docs/README.md#spi-pins) | Pins shared by XIP and the debug bridge |
| [XIP Controller](docs/README.md#xip-controller) | Execute-in-place from SPI flash |
| [Debug Bridge](docs/README.md#debug-bridge) | SPI frames, commands, reply and `HALT` |
| [Simulation](docs/README.md#simulation) | Dependencies, Makefile variables and targets |

## :file_folder: Project Structure

- [`ips/`](ips/): IP blocks, as Git submodules: [`cpu`](ips/cpu/), [`uart`](ips/uart/), [`qpe`](ips/qpe/), [`gpio`](ips/gpio/), [`spi`](ips/spi/).
- [`rtl/cpu/`](rtl/cpu/): the SoC's processor: the Leaf core with the QPE coprocessor.
- [`rtl/soc/`](rtl/soc/): the rest of the SoC RTL.
- [`tbs/`](tbs/): the SoC testbenches and simulation models, in [`vhdl/`](tbs/vhdl/) (GHDL) and [`verilog/`](tbs/verilog/) (Icarus, on the converted netlist).
- [`sw/`](sw/): bootloader, libraries and C/assembly examples.
- [`docs/`](docs/README.md): documentation.

## :rocket: Quick Start

Needs GHDL, `riscv32-unknown-elf-gcc` and GNU Make.

```bash
git submodule update --init --recursive
make -C sw/c/hello-world
make run PROGRAM=sw/c/hello-world/hello-world.bin
```

The program's UART output is printed to stdout.

## :balance_scale: License

This project is licensed under the **MIT License**. See the [LICENSE](LICENSE) file for the full text.

---

<p align="center">2026</p>
