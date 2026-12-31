# :computer: Software

Software for the Leaf SoC:

| Folder | Contents |
|--------|----------|
| [`boot/`](boot/) | Bootloader in the boot ROM |
| [`asm/`](asm/) | Assembly programs, with shared code in `asm/common/` |
| [`c/`](c/) | C programs, with startup code and drivers in `c/common/` |
| [`coremark/`](coremark/) | CoreMark benchmark port |
| [`utils/`](utils/) | `load_bin.py`, the host side of the UART upload |

## Boot ROM (`boot/`)

The bootloader in the SoC's boot ROM: UART loader and trap handler. It is built into `boot_pkg.vhd` for `rtl/soc/` (`make boot` from the repository root); [its README](boot/README.md) describes the protocol.

## Programs

`make` in `asm/` or `c/` builds every program in that folder, and `make clean` cleans them; `make <program>` builds one and `make list` names them all.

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

## Writing a Program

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
| `RISCV_GCC_OPTS` | `-Os`, linked with `LDSCRIPT`, newlib and section garbage collection | the same |

Programs are linked into RAM1 (`0x90000000`) and loaded there whole, so there is no copy from a load address. The boot ROM leaves the UART at 115200 baud, so a program can print without setting it up.

### C

`crt0.S` clears `.bss`, sets `sp` to the top of RAM1 and `gp`, and calls `main`; if `main` returns, it loops forever. `soc.ld` puts the code, data and stack in RAM1. Data placed in RAM0 with `__attribute__((section(".ram0")))` is neither loaded nor cleared: see the [memory map](../docs/README.md#memory-map) and [RAMs](../docs/README.md#rams).

A program that needs only part of the shared code lists it in `APP_SRC` and leaves out `SYSCALLS`, to stay small, e.g. `APP_SRC = main.c ../common/leaf.c ../common/qpe.c $(STARTUP)`. A program that uses `printf` can add `-specs=nano.specs` to `RISCV_GCC_OPTS` for the smaller newlib (`hello-world` does).

### Assembly

The assembly programs set `RISCV_GCC_OPTS = -nostartfiles -nostdlib -Ttext 0x90000000 ...`: there is no startup code, the first instruction of the first source runs first, and the program sets `sp` itself if it needs a stack.

### Shared Code

| C (`c/common/`) | Assembly (`asm/common/`) | Contents |
|-----------------|--------------------------|----------|
| `leaf.c`/`leaf.h` | `uart.S`, `soc.inc` | UART, cycle counter and delays, number conversion, memory map |
| `gpio.c`/`gpio.h` | `gpio.inc` | GPIO, see [GPIO](../docs/README.md#gpio) |
| `qpe.c`/`qpe.h` | `qpe.inc` | Pulse generator, COP interface, see [QPE](../docs/README.md#pulse-generator-qpe) |
| `qpe_mmio.c`/`qpe_mmio.h` | `qpe_mmio.inc` | Pulse generator, MMIO interface |
| `crt0.S`, `syscalls.c`, `soc.ld` | `soc.ld` | Startup, newlib system calls (UART), linker script |

A program runs on a SoC built for the same QPE interface; the two APIs are not interchangeable.

## Running

In simulation, from the repository root (see the [README](../README.md)):

```bash
make -C sw/c/hello-world
make run PROGRAM=sw/c/hello-world/hello-world.bin
```

On a board, the boot ROM loads a program over the UART ([protocol](boot/README.md#protocol)). From this folder, with [pyserial](https://pypi.org/project/pyserial/) installed:

```bash
make upload BIN=./c/hello-world/hello-world.bin PORT=/dev/ttyUSB0
make monitor PORT=/dev/ttyUSB0
```

`upload` runs `utils/load_bin.py`, which toggles DTR, sends a break, loads the program into RAM1 and sends `RAM1_JUMP_CMD`; it has no RAM0 mode. `monitor` opens a terminal on the port. Both take `BAUD` (default `115200`).

## CoreMark

```bash
make coremark      # build coremark/coremark.bin
make run           # build and simulate it, logging to logs/
make run-quick     # the same, stopped after 75M cycles
```

`SW_ITERATIONS` sets the iteration count (default 1000) and `CORE_DEBUG` (default 1 here, 0 when built from `coremark/` directly) its debug output. Each run writes `logs/coremark-<date>.log` and points `logs/coremark-latest.log` at it.
