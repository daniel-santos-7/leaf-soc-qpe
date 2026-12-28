# Simulation

The whole design analyses as **VHDL-93** with GHDL.

## Dependencies
To build and simulate the project, ensure the following tools are installed:

- **GHDL:** VHDL simulator for logic verification.
- **RISC-V Toolchain:** `riscv32-unknown-elf-gcc` (must support `-march=rv32i -mabi=ilp32`).
- **GNU Make:** Used to orchestrate the build and simulation process.
- **Spike:** (Optional) Required only by the CPU differential test suite in `ips/cpu/verif/tests`.
- **GTKWave:** (Optional) Recommended for viewing `.ghw` waveform files.

## Running a Simulation

1. **Initialize Submodules:**
   ```bash
   git submodule update --init --recursive
   ```

2. **Build the Software:**
   ```bash
   make -C sw/c/hello_world
   ```

3. **Execute Simulation:**
   ```bash
   make run PROGRAM=sw/c/hello_world/hello_world.bin
   ```

   The program's UART TX is decoded to stdout, so `printf`/`uart_puts` is the primary debugging channel.

4. **View Waveforms:**
   ```bash
   make run PROGRAM=sw/c/hello_world/hello_world.bin WAVEFORM=ghw
   gtkwave waves/hello_world.ghw
   ```

## Makefile Variables

| Variable | Default | Description |
|----------|---------|-------------|
| `PROGRAM` | `sw/asm/hello-world/hello-world.bin` | `.bin` to run; also names the waveform and CSV outputs |
| `RUN_CYCLES` | `500000` | Simulated cycles after load; CoreMark needs tens of millions |
| `QPE_IF` | `COP` | `COP` or `MMIO` — see [Pulse Generator](qpe.md) |
| `TECH_DIR` | `tech` | Directory with the technology sources for the `-tech` targets and `run-verilog` |
| `WAVEFORM` | *(none)* | `ghw` or `fst`; written to `waves/<program>.<ext>` |
| `SAMPLES` | *(none)* | `1` dumps every active I/Q sample to `waves/<program>.csv` as `cycle,sig_i,sig_q` |
| `DBG` | *(none)* | `1` runs the debug bridge check (with `sw/c/hello_world`, ends with `DBG ok`) |
| `ROLE` | *(none)* | `1` runs the debug → XIP → debug role change check with `sw/c/role_test` (ends with `ROLE ok`) |
| `COLL` | *(none)* | `1` runs the RAM1 store/fetch collision check with `sw/asm/coll-test` |
| `TRAP` | *(none)* | `1` runs the boot ROM trap handler check with `sw/asm/trap-test` (ends with `TRAP ok`) |
| `BOOT_RAM0` | *(none)* | `1` uploads `PROGRAM` over the UART into RAM0 and starts it there, instead of preloading RAM1 (slow) |
| `RAM0` | *(none)* | `0` builds the SoC without RAM0; refused with `BOOT_RAM0`, `DBG`, `ROLE` or `COLL` |
| `RAM1` | *(none)* | `0` builds the SoC without RAM1; needs `BOOT_RAM0=1` |
| `RAM1_MACRO` | *(none)* | `0` builds RAM1 from flip-flops instead of macros; it is not preloaded, so it needs `BOOT_RAM0=1` |

`make clean` drops `work/` and `waves/`. Adding a source is picked up automatically, but renaming or deleting one needs a `make clean`.

## Other Targets

```bash
make -C ips/cpu/verif/tests compare                       # CPU differential suite (needs Spike)
make -C ips/qpe run                                       # pulse generator IP testbench
make -C sw run-quick                                      # build CoreMark + simulate, log to sw/logs/
make -C sw upload BIN=./c/hello_world/hello_world.bin PORT=/dev/ttyUSB0
make rtl-tar                                              # synthesisable sources in dist/leaf_soc_rtl.tar
make verilog                                              # Verilog netlist in dist/leaf_soc.v
make verilog-tech                                         # dist/leaf_soc.v with RAM1 on macros, plus dist/sram_dp_tech.v
make run-verilog PROGRAM=...                              # both in Icarus with the cell's Verilog model
make area                                                 # per-module area estimate (needs Yosys with the GHDL plugin)
make area-tech                                            # the same with RAM1 on the technology RAM
```

`make rtl-tar` packs the synthesisable sources, flat, with a `files.f` in analysis order:

```bash
mkdir rtl && tar -xf dist/leaf_soc_rtl.tar -C rtl && cd rtl
ghdl -a $(cat files.f) && ghdl --synth --out=none -gRAM1_EN=true -gRAM1_MACRO=true leaf_soc
```

The tarball holds no technology file. With `RAM1_MACRO=true`, each of the eight RAM1 macros is an `sram_dp` black box (`soc/sram_dp.vhdl` has its ports); the integrator supplies `sram_dp` for the target memory in the back-end flow. With `RAM1_MACRO=false` (default) RAM1 is flip-flops.

`make verilog` converts the same sources with `ghdl --synth --out=verilog` into one hierarchical Verilog file with the top module `leaf_soc`. Generics are fixed at conversion: `QPE_IF` picks the interface (default `COP`), RAM1 is included unless `RAM1=0`, as flip-flops unless `RAM1_MACRO=1`, which leaves each macro as an `sram_dp` black box. `make verilog-tech` converts with `RAM1_MACRO=1` and also converts the technology `sram_dp` from `TECH_DIR` into `dist/sram_dp_tech.v`, which leaves the SRAM cell as a black box; that file follows the technology's licence terms, not this repository's.

`make run-verilog` simulates the output of `make verilog-tech` in Icarus Verilog with `tbs/leaf_soc_tb.v` and the memory compiler's Verilog model of the cell, from `TECH_DIR`. `scripts/ram1_hex.py` splits `PROGRAM` into one file per macro, which `TECH_DIR/ram1_preload.vh` loads after reset; the testbench then sends `RAM1_JUMP_CMD` and prints the UART. It takes `PROGRAM`, `RUN_CYCLES` and `QPE_IF`. The cell model reports unknown inputs during the first reset cycle; they are harmless, since the preload comes after.

`make area` synthesises the SoC with Yosys down to generic gates and reports transistors and flip-flops per module, to compare blocks (not a cell-library area). It takes `QPE_IF`, `RAM0`, `RAM1` and `AREA_DEPTH` (default 3). `make area` leaves RAM1 out unless `RAM1=1`; `make area-tech` puts it on the technology RAM unless `RAM1=0`.
