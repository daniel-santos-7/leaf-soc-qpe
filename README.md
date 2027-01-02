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
| [CPU](docs/README.md#cpu) | Core, CSRs and interrupts |
| [Bus & Interconnect](docs/README.md#bus--interconnect) | Crossbar, responses, errors, stalls and memory map |
| [Boot ROM](docs/README.md#boot-rom) | UART commands, program upload and trap handler |
| [RAMs](docs/README.md#rams) | Optional RAMs, linking, macro-based RAM |
| [UART](docs/README.md#uart) | Registers and baud rate |
| [GPIO](docs/README.md#gpio) | Registers, pins and interrupt |
| [Pulse Generator](docs/README.md#pulse-generator-qpe) | COP and MMIO interfaces, registers, APIs, DAC port |
| [XIP Controller](docs/README.md#xip-controller) | Execute-in-place from SPI flash |
| [Debug Bridge](docs/README.md#debug-bridge) | SPI frames, commands, reply and `HALT` |
| [SPI Pins](docs/README.md#spi-pins) | Pins shared by XIP and the debug bridge |
| [System Controller](docs/README.md#system-controller) | Clock and resets |

## :file_folder: Project Structure

- [`ips/`](ips/): IP blocks, as Git submodules: [`cpu`](ips/cpu/), [`uart`](ips/uart/), [`qpe`](ips/qpe/), [`gpio`](ips/gpio/), [`spi`](ips/spi/).
- [`rtl/cpu/`](rtl/cpu/): the SoC's processor: the Leaf core with the QPE coprocessor.
- [`rtl/soc/`](rtl/soc/): the rest of the SoC RTL.
- [`tbs/`](tbs/): the SoC testbenches and simulation models, in [`vhdl/`](tbs/vhdl/) (GHDL) and [`verilog/`](tbs/verilog/) (Icarus, on the converted netlist).
- [`sw/`](sw/): bootloader, libraries and C/assembly examples.
- [`docs/`](docs/README.md): documentation.

## :rocket: Simulation

The whole design analyses as **VHDL-93** with GHDL.

### Dependencies

To build and simulate the project, ensure the following tools are installed:

- **GHDL:** VHDL simulator for logic verification.
- **RISC-V Toolchain:** `riscv32-unknown-elf-gcc` (must support `-march=rv32i -mabi=ilp32`).
- **GNU Make:** Used to orchestrate the build and simulation process.
- **Spike:** (Optional) Required only by the CPU differential test suite in `ips/cpu/verif/tests`.
- **GTKWave:** (Optional) Recommended for viewing `.ghw` waveform files.
- **Icarus Verilog:** (Optional) Required only by `make run-verilog`, which also needs the SRAM cell model in `tech/`.

### Running a Simulation

1. **Initialize Submodules:**
   ```bash
   git submodule update --init --recursive
   ```

2. **Build the Software:**
   ```bash
   make -C sw/c/hello-world
   ```

3. **Execute Simulation:**
   ```bash
   make run PROGRAM=sw/c/hello-world/hello-world.bin
   ```

   The program's UART TX is decoded to stdout, so `printf`/`uart_puts` is the primary debugging channel.

4. **View Waveforms:**
   ```bash
   make run PROGRAM=sw/c/hello-world/hello-world.bin WAVEFORM=ghw
   gtkwave waves/hello-world.ghw
   ```

### Tests

Each test is a folder in `tbs/tests/`: `test.mk` holds the Makefile variables it needs and, optionally, `expect.txt` the output to check. `T=<name>` loads both into `make run` or `make run-verilog`:

```bash
make test-list                  # each test, its variables and whether it has expect.txt
make run T=xip                  # GHDL with tbs/tests/xip/
make run-verilog T=trap         # Icarus with tbs/tests/trap/
```

The variables also say how the program reaches memory: preloaded into RAM1 by default, uploaded over the UART into RAM1 with `UART_LOAD = 1` (`run-verilog` only) or into RAM0 with `BOOT_RAM0 = 1`. A variable on the command line overrides the file, as in `make run T=ram RUN_CYCLES=8000000`. Build the test's program first.

The testbench decides the result. `expect.txt` holds one text per line, each a piece of UART output, and empty lines are skipped. The Verilog testbench looks for the lines in order, each after the previous one: it reports `PASS` and stops as soon as the last one appears, or fails (non-zero exit) naming the missing line when `RUN_CYCLES` run out first, so `RUN_CYCLES` is a time limit. The VHDL testbench checks only the last line, passed as `EXPECT`. `DBG`, `ROLE`, `COLL` and `TRAP` run their own checks, which fail the simulation on a mismatch and stop it after the `ok` report. Without either, the simulation runs `RUN_CYCLES` and checks nothing.

### Makefile Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `PROGRAM` | `sw/asm/hello-world/hello-world.bin` | `.bin` to run; also names the waveform and CSV outputs |
| `RUN_CYCLES` | `500000` | Simulated cycles after load, or the time limit with `EXPECT`; CoreMark needs tens of millions |
| `QPE_IF` | `COP` | `COP` or `MMIO` — see [Pulse Generator](docs/README.md#pulse-generator-qpe) |
| `T` | *(none)* | Test in `tbs/tests/` whose variables to use |
| `EXPECT_FILE` | `tbs/tests/<T>/expect.txt` | Lines the UART output must contain, in order (`run-verilog`) |
| `EXPECT` | last line of `EXPECT_FILE` | Text the UART output must contain (`run`); the testbench stops on it and fails without it |
| `WAVEFORM` | *(none)* | `ghw` or `fst`; written to `waves/<program>.<ext>` |
| `SAMPLES` | *(none)* | `1` dumps every active I/Q sample to `waves/<program>.csv` as `cycle,sig_i,sig_q` |
| `DBG` | *(none)* | `1` runs the debug bridge check (with `sw/c/hello-world`, ends with `DBG ok`) |
| `ROLE` | *(none)* | `1` runs the debug → XIP → debug role change check with `sw/c/role-test` (ends with `ROLE ok`) |
| `COLL` | *(none)* | `1` runs the RAM1 store/fetch collision check with `sw/asm/coll-test` |
| `TRAP` | *(none)* | `1` runs the boot ROM trap handler check with `sw/asm/trap-test` (ends with `TRAP ok`) |
| `BOOT_RAM0` | *(none)* | `1` uploads `PROGRAM` over the UART into RAM0 and starts it there, instead of preloading RAM1 (slow) |
| `UART_LOAD` | *(none)* | `1` makes `run-verilog` upload `PROGRAM` over the UART into RAM1 and start it, instead of preloading it (slow) |
| `RAM0` | *(none)* | `0` builds the SoC without RAM0; refused with `BOOT_RAM0`, `DBG`, `ROLE` or `COLL` |
| `RAM1` | *(none)* | `0` builds the SoC without RAM1; needs `BOOT_RAM0=1` |
| `RAM1_MACRO` | *(none)* | `0` builds RAM1 from flip-flops instead of macros; it is not preloaded, so it needs `BOOT_RAM0=1` |

`make clean` drops `work/` and `waves/`. Adding a source is picked up automatically, but renaming or deleting one needs a `make clean`.

### Other Targets

```bash
make -C ips/cpu/verif/tests compare                       # CPU differential suite (needs Spike)
make -C ips/qpe run                                       # pulse generator IP testbench
make -C sw run-quick                                      # build CoreMark + simulate, log to sw/logs/
make -C sw upload BIN=./c/hello-world/hello-world.bin PORT=/dev/ttyUSB0
make boot                                                 # rebuild the boot ROM from sw/boot into rtl/soc/boot_pkg.vhd
make verilog                                              # Verilog netlist in dist/leaf_soc.v
make release                                              # versioned package: netlist, sources, manifest
make run-verilog PROGRAM=...                              # dist/leaf_soc.v with RAM1 on macros, in Icarus
make area                                                 # per-module area estimate (needs Yosys with the GHDL plugin)
make syn-check                                            # Yosys structural check of leaf_soc in both QPE_IF modes
```

`make verilog` converts the synthesisable sources with `ghdl --synth --out=verilog` into one hierarchical Verilog file with the top module `leaf_soc`. Generics are fixed at conversion: `QPE_IF` picks the interface (default `COP`), RAM1 is included unless `RAM1=0`, as flip-flops unless `RAM1_MACRO=1`, which leaves each macro as an `sram_dp` black box.

`make release` builds `dist/leaf-soc-qpe-<version>.tar.gz`, named by `git describe` (a tag such as `v0.1.0` on `main`). The package holds files only, no directories: `leaf_soc.v` converted with `QPE_IF_COP`, `RAM1_EN` and `RAM1_MACRO` set to `true`, the synthesisable VHDL with `files.f` in analysis order, `MANIFEST` (version, commit, generics) and `SHA256SUMS`. Each tagged version is published as an asset of its GitHub release. Other generics are synthesised from the package sources:

```bash
mkdir soc && tar -xzf leaf-soc-qpe-v0.1.0.tar.gz -C soc && cd soc
ghdl -a $(cat files.f) && ghdl --synth --out=verilog -gQPE_IF_COP=false -gRAM1_EN=true -gRAM1_MACRO=true leaf_soc > leaf_soc_mmio.v
```

The package holds no technology file. With `RAM1_MACRO=true`, each of the eight RAM1 macros is an `sram_dp` black box (`rtl/soc/sram_dp.vhd` has its ports); the integrator supplies `sram_dp` for the target memory in the back-end flow.

`make run-verilog` converts the SoC with RAM1 on macros and simulates `dist/leaf_soc.v` in Icarus Verilog with `tbs/verilog/` and the SRAM cell model. The cell model is under NDA and not in the repository: `tech/` (gitignored) must hold `sram_dp.v`, which maps the `sram_dp` black box onto the cell, `ram.v`, the cell, and `ram1_preload.vh`, the body of the preload loop that copies `PROGRAM` into the eight cells; without them `make run-verilog` stops. `leaf_soc_harness.v` instantiates the SoC and holds every testbench routine: the clock and reset, a UART that prints what the SoC sends, the host side of the boot ROM protocol and of the debug bridge, a flash that answers the Read command (`03h`) and holds a copy of `PROGRAM`, the preload of `PROGRAM` into the eight macros after reset, and a DAC that captures `sig_i`/`sig_q` on `dac_clk`, checks that they are 0 during reset, their setup and hold, and the `dac_dat` value while the generator is idle, and with `SAMPLES=1` writes the same CSV as `make run`. Each testbench is a top module that instantiates only the harness, and the Makefile compiles the one asked for: `leaf_soc_tb.v` (default) loads `PROGRAM` and runs it, preloading RAM1 and sending `RAM1_JUMP_CMD`, or with `UART_LOAD=1` or `BOOT_RAM0=1` uploading it through the boot ROM into RAM1 or RAM0; `dbg_tb.v` (`DBG=1`) and `trap_tb.v` (`TRAP=1`) preload and start `PROGRAM`, then run the debug bridge and the boot ROM trap handler checks. It takes `PROGRAM`, `RUN_CYCLES`, `QPE_IF`, `UART_LOAD`, `BOOT_RAM0`, `DBG`, `TRAP`, `SAMPLES`, `EXPECT_FILE` and `T`.

`make area` synthesises the SoC with Yosys down to generic gates and reports transistors and flip-flops per module, to compare blocks (not a cell-library area). It takes `QPE_IF`, `RAM0`, `RAM1` and `AREA_DEPTH` (default 3); RAM1 is left out unless `RAM1=1`, and is then flip-flops.

`make syn-check` synthesises `leaf_soc` with RAM1 on macros (`sram_dp` black boxes) in both `QPE_IF` modes and fails on a latch, a combinational loop or a multiply driven or undriven signal (`check -assert`). It prints, per mode, `0 problems`, `8 sram_dp` and the memory bits left in flip-flops.

## :balance_scale: License

This project is licensed under the **MIT License**. See the [LICENSE](LICENSE) file for the full text.

---

<p align="center">2026</p>
