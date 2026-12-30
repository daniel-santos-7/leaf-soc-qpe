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
| `TECH_DIR` | `tech` | Directory with the technology `sram_dp.v`, the cell model and the preload, for `run-verilog` and `area-tech` |
| `WAVEFORM` | *(none)* | `ghw` or `fst`; written to `waves/<program>.<ext>` |
| `SAMPLES` | *(none)* | `1` dumps every active I/Q sample to `waves/<program>.csv` as `cycle,sig_i,sig_q` |
| `DBG` | *(none)* | `1` runs the debug bridge check (with `sw/c/hello-world`, ends with `DBG ok`) |
| `ROLE` | *(none)* | `1` runs the debug → XIP → debug role change check with `sw/c/role-test` (ends with `ROLE ok`) |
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
make -C sw upload BIN=./c/hello-world/hello-world.bin PORT=/dev/ttyUSB0
make boot                                                 # rebuild the boot ROM from sw/asm/boot into rtl/soc/boot_pkg.vhd
make dist/leaf_soc_rtl.tar                                # synthesisable sources, flat, with files.f
make verilog                                              # Verilog netlist in dist/leaf_soc.v
make release                                              # versioned package: netlist, sources, manifest
make run-verilog PROGRAM=...                              # dist/leaf_soc.v with RAM1 on macros, in Icarus with the technology cell
make area                                                 # per-module area estimate (needs Yosys with the GHDL plugin)
make area-tech                                            # the same with RAM1 on the technology RAM
make syn-check                                            # Yosys structural check of leaf_soc in both QPE_IF modes
```

`make dist/leaf_soc_rtl.tar` packs the synthesisable sources, flat, with a `files.f` in analysis order:

```bash
mkdir rtl && tar -xf dist/leaf_soc_rtl.tar -C rtl && cd rtl
ghdl -a $(cat files.f) && ghdl --synth --out=none -gRAM1_EN=true -gRAM1_MACRO=true leaf_soc
```

The tarball holds no technology file. With `RAM1_MACRO=true`, each of the eight RAM1 macros is an `sram_dp` black box (`rtl/soc/sram_dp.vhd` has its ports); the integrator supplies `sram_dp` for the target memory in the back-end flow. With `RAM1_MACRO=false` (default) RAM1 is flip-flops.

`make verilog` converts the same sources with `ghdl --synth --out=verilog` into one hierarchical Verilog file with the top module `leaf_soc`. Generics are fixed at conversion: `QPE_IF` picks the interface (default `COP`), RAM1 is included unless `RAM1=0`, as flip-flops unless `RAM1_MACRO=1`, which leaves each macro as an `sram_dp` black box.

`make release` builds `dist/leaf-soc-qpe-<version>.tar.gz`, named by `git describe` (a tag such as `v0.1.0` on `main`). The package holds files only, no directories: `leaf_soc.v` converted with `QPE_IF_COP`, `RAM1_EN` and `RAM1_MACRO` set to `true` (each RAM1 macro an `sram_dp` black box), the synthesisable VHDL with `files.f` in analysis order, `MANIFEST` (version, commit, generics) and `SHA256SUMS`. Each tagged version is published as an asset of its GitHub release.

`make run-verilog` converts with `RAM1_MACRO=1` and simulates `dist/leaf_soc.v` in Icarus Verilog with `tbs/leaf_soc_tb.v`, `TECH_DIR/sram_dp.v` and the memory compiler's Verilog model of the cell. `scripts/ram1_hex.py` splits `PROGRAM` into one file per macro, which `TECH_DIR/ram1_preload.vh` loads after reset; the testbench then sends `RAM1_JUMP_CMD` and prints the UART. It takes `PROGRAM`, `RUN_CYCLES` and `QPE_IF`. The cell model reports unknown inputs during the first reset cycle; they are harmless, since the preload comes after.

`make area` synthesises the SoC with Yosys down to generic gates and reports transistors and flip-flops per module, to compare blocks (not a cell-library area). It takes `QPE_IF`, `RAM0`, `RAM1` and `AREA_DEPTH` (default 3). `make area` leaves RAM1 out unless `RAM1=1`; `make area-tech` puts it on macros, through `TECH_DIR/sram_dp.v` with the cell as a black box, unless `RAM1=0`.

`make syn-check` synthesises `leaf_soc` with RAM1 on macros (`sram_dp` black boxes) in both `QPE_IF` modes and fails on a latch, a combinational loop or a multiply driven or undriven signal (`check -assert`). It prints, per mode, `0 problems`, `8 sram_dp` and the memory bits left in flip-flops.
