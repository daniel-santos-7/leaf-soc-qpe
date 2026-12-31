# Simulation

The whole design analyses as **VHDL-93** with GHDL.

## Dependencies
To build and simulate the project, ensure the following tools are installed:

- **GHDL:** VHDL simulator for logic verification.
- **RISC-V Toolchain:** `riscv32-unknown-elf-gcc` (must support `-march=rv32i -mabi=ilp32`).
- **GNU Make:** Used to orchestrate the build and simulation process.
- **Spike:** (Optional) Required only by the CPU differential test suite in `ips/cpu/verif/tests`.
- **GTKWave:** (Optional) Recommended for viewing `.ghw` waveform files.
- **Icarus Verilog:** (Optional) Required only by `make run-verilog`.

## Running a Simulation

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

## Makefile Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `PROGRAM` | `sw/asm/hello-world/hello-world.bin` | `.bin` to run; also names the waveform and CSV outputs |
| `RUN_CYCLES` | `500000` | Simulated cycles after load; CoreMark needs tens of millions |
| `QPE_IF` | `COP` | `COP` or `MMIO` — see [Pulse Generator](qpe.md) |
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

## Other Targets

```bash
make -C ips/cpu/verif/tests compare                       # CPU differential suite (needs Spike)
make -C ips/qpe run                                       # pulse generator IP testbench
make -C sw run-quick                                      # build CoreMark + simulate, log to sw/logs/
make -C sw upload BIN=./c/hello-world/hello-world.bin PORT=/dev/ttyUSB0
make boot                                                 # rebuild the boot ROM from sw/asm/boot into rtl/soc/boot_pkg.vhd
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

`make run-verilog` converts the SoC with RAM1 on macros and simulates `dist/leaf_soc.v` in Icarus Verilog with `tbs/verilog/`: `leaf_soc_tb.v`, `sram_dp.v`, a behavioural model of the macro, `uart_model.v`, which sends bytes to the SoC and prints what it receives, `boot_host.v`, the host side of the boot ROM protocol, `dbg_host.v`, the host side of the debug bridge, `spi_flash_model.v`, a flash that answers the Read command (`03h`) and holds a copy of `PROGRAM`, and `clock_reset.v`, the clock and reset. The testbench loads `PROGRAM` into the eight macros, sends `RAM1_JUMP_CMD` and prints the UART; with `UART_LOAD=1` or `BOOT_RAM0=1` it uploads `PROGRAM` through the boot ROM into RAM1 or RAM0 instead, and with `DBG=1` it runs the debug bridge check before the program's cycles. It takes `PROGRAM`, `RUN_CYCLES`, `QPE_IF`, `UART_LOAD`, `BOOT_RAM0` and `DBG`.

`make area` synthesises the SoC with Yosys down to generic gates and reports transistors and flip-flops per module, to compare blocks (not a cell-library area). It takes `QPE_IF`, `RAM0`, `RAM1` and `AREA_DEPTH` (default 3); RAM1 is left out unless `RAM1=1`, and is then flip-flops.

`make syn-check` synthesises `leaf_soc` with RAM1 on macros (`sram_dp` black boxes) in both `QPE_IF` modes and fails on a latch, a combinational loop or a multiply driven or undriven signal (`check -assert`). It prints, per mode, `0 problems`, `8 sram_dp` and the memory bits left in flip-flops.
