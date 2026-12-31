# :computer: Software

Programs for the Leaf SoC, in C (`c/`) and assembly (`asm/`), plus the boot ROM (`boot/`), the CoreMark benchmark (`coremark/`) and the serial upload tool (`utils/`).

## Boot ROM (`boot/`)

The bootloader in the SoC's boot ROM: UART loader and trap handler. It is built into `boot_pkg.vhd` for `rtl/soc/` (`make boot` from the repository root); [its README](boot/README.md) describes the protocol.

## Programs

### Assembly (`asm/`)

| Folder | Description |
|--------|-------------|
| [`coll-test`](asm/coll-test/) | RAM1 store/fetch collision check (`COLL=1`) |
| [`gpio-test`](asm/gpio-test/) | GPIO registers |
| [`hello-world`](asm/hello-world/) | Prints a line over the UART; the default `PROGRAM` |
| [`iq-pulse`](asm/iq-pulse/) | One DRAG-corrected I/Q pulse through the QPE CSRs |
| [`pulse-gen`](asm/pulse-gen/) | Qubit-control pulse sequence through the QPE CSRs |
| [`qpe-pulse-test`](asm/qpe-pulse-test/) | Pulse samples check, COP interface (`SAMPLES=1`) |
| [`qpe-pulse-test-mmio`](asm/qpe-pulse-test-mmio/) | The same samples through the MMIO interface (`QPE_IF=MMIO`) |
| [`qpe-test`](asm/qpe-test/) | QPE CSRs and wait check |
| [`rabi`](asm/rabi/) | Rabi amplitude sweep, no UART |
| [`rabi-env`](asm/rabi-env/) | Envelope duration sweep, no UART |
| [`ramsey`](asm/ramsey/) | Two-pulse Ramsey sequence sweeping `DELAY` |
| [`trap-test`](asm/trap-test/) | Boot ROM trap handler check (`TRAP=1`) |

### C (`c/`)

| Folder | Description |
|--------|-------------|
| [`array-sort`](c/array-sort/) | Sorts a small array |
| [`factorial`](c/factorial/) | Prints `10!` |
| [`fibonacci`](c/fibonacci/) | Prints the first Fibonacci numbers |
| [`gpio-test`](c/gpio-test/) | GPIO registers and interrupt |
| [`hello-world`](c/hello-world/) | Prints over the UART with `printf` |
| [`qpe-demo`](c/qpe-demo/) | π and π/2 pulses through the COP API |
| [`qpe-demo-mmio`](c/qpe-demo-mmio/) | The same pulses through the MMIO API |
| [`rabi`](c/rabi/) | Rabi amplitude sweep |
| [`ram-test`](c/ram-test/) | RAM1 end to end |
| [`ram0-test`](c/ram0-test/) | RAM0 through both ports |
| [`ramsey`](c/ramsey/) | Ramsey delay sweep: two π/2 pulses and a readout |
| [`role-test`](c/role-test/) | XIP/debug role change check (`ROLE=1`) |
| [`t1`](c/t1/) | T1 sequence: π pulse, delay, readout |
| [`uart-io`](c/uart-io/) | Interactive UART input and output |
| [`xip-test`](c/xip-test/) | Runs code from the SPI flash and compares it with RAM1 |

## Toolchain

The programs build with the [RISC-V GNU toolchain](https://github.com/riscv-collab/riscv-gnu-toolchain) (`riscv32-unknown-elf-*`, newlib), configured for the core:

```bash
./configure --prefix=/opt/riscv --with-arch=rv32i --with-abi=ilp32
make
```

Put `/opt/riscv/bin` on the `PATH`.

## Writing a program

Create a folder under `c/` or `asm/` with the sources and a Makefile that names the program and includes the shared rules:

```Makefile
APP_EXE = my-program
include ../common/common.mk
```

`make` in that folder produces `my-program.elf`, `my-program.bin` (what the SoC loads) and `my-program.debug` (the disassembly). `common.mk` takes these variables:

| Variable | C default | Assembly default |
|----------|-----------|------------------|
| `APP_SRC` | every `*.c`, `*.cpp`, `*.s` and `*.S` in the folder, plus `STARTUP` and `SYSCALLS` | every `*.s` and `*.S` in the folder |
| `STARTUP` | `../common/crt0.S` | — |
| `SYSCALLS` | `../common/syscalls.c` (newlib) | — |
| `LDSCRIPT` | `../common/soc.ld` | `../common/soc.ld` |

`soc.ld` links the program into RAM1 (`0x90000000`); see the [memory map](../docs/README.md#memory-map) and [RAMs](../docs/README.md#rams) for the `.ram0` section. The shared code in each `common/`:

| C (`c/common/`) | Assembly (`asm/common/`) | Contents |
|-----------------|--------------------------|----------|
| `leaf.c`/`leaf.h` | `uart.S`, `soc.inc` | UART, delays, memory map |
| `gpio.c`/`gpio.h` | `gpio.inc` | GPIO, see [GPIO](../docs/README.md#gpio) |
| `qpe.c`/`qpe.h` | `qpe.inc` | Pulse generator, COP interface, see [QPE](../docs/README.md#pulse-generator-qpe) |
| `qpe_mmio.c`/`qpe_mmio.h` | `qpe_mmio.inc` | Pulse generator, MMIO interface |

Add the files a program needs to `APP_SRC`, e.g. `APP_SRC = main.c ../common/leaf.c ../common/qpe.c $(STARTUP)`.

## Running

In simulation, from the repository root (see the [README](../README.md)):

```bash
make -C sw/c/hello-world
make run PROGRAM=sw/c/hello-world/hello-world.bin
```

On a board, the boot ROM loads a program over the UART. From this folder, with [pyserial](https://pypi.org/project/pyserial/) installed:

```bash
make upload BIN=./c/hello-world/hello-world.bin PORT=/dev/ttyUSB0
make monitor PORT=/dev/ttyUSB0
```

`upload` runs `utils/load_bin.py`, which writes the program to RAM1 and jumps to it; `monitor` opens a terminal on the port. Both take `BAUD` (default `115200`).

## CoreMark

```bash
make coremark      # build coremark/coremark.bin
make run           # build and simulate it, logging to logs/
make run-quick     # the same with a shorter run
```

`SW_ITERATIONS` sets the iteration count.
