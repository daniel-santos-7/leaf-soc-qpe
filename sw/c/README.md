# C Programs

C programs for the Leaf SoC, built with newlib and linked into RAM1 (`0x90000000`).

## Building

```bash
make                # every program
make hello-world    # one program
make clean          # every program
make list           # the program names
```

Each program folder has its own Makefile, so `make -C hello-world` works too. It produces `hello-world.elf`, `hello-world.bin` (what the SoC loads) and `hello-world.debug` (the disassembly).

## Programs

Run from the repository root with `make run PROGRAM=sw/c/<name>/<name>.bin`, plus the options listed.

| Program | Description | Options | Expected output |
|---------|-------------|---------|-----------------|
| [`array-sort`](array-sort/) | Sorts five integers | | `0 9 12 14 23` |
| [`factorial`](factorial/) | Computes `10!` | | `10! = 3628800` |
| [`fibonacci`](fibonacci/) | The first ten Fibonacci numbers | | `0 1 1 2 3 5 8 13 21 34` |
| [`gpio-test`](gpio-test/) | GPIO registers and the edge interrupt | `RUN_CYCLES=1200000` | ends with a `GPIO irq` line |
| [`hello-world`](hello-world/) | `printf` over the UART | | `Hello World!`, `Leaf is working.` |
| [`qpe-demo`](qpe-demo/) | π and π/2 pulses through the COP API | | `qpe_demo` and a dot per pulse |
| [`qpe-demo-mmio`](qpe-demo-mmio/) | The same pulses through the MMIO API | `QPE_IF=MMIO` | as `qpe-demo` |
| [`rabi`](rabi/) | Rabi amplitude sweep | | pulses only, no UART |
| [`ram-test`](ram-test/) | RAM1 end to end: words, bytes and halfwords | `RUN_CYCLES=6000000` | `checksum 52E41464`, `errors 00000000` |
| [`ram0-test`](ram0-test/) | RAM0 through both ports: data, then code copied in and run | | `sum=d2072fde err=0`, `exec=42` |
| [`ramsey`](ramsey/) | Ramsey delay sweep: two π/2 pulses and a readout | | one line per step, then `done` |
| [`role-test`](role-test/) | SPI port handover between the debug bridge and XIP | `ROLE=1 RUN_CYCLES=200000` | `ROLE ok` |
| [`t1`](t1/) | T1 sequence: π pulse, delay, readout | | one line per step, then `done` |
| [`uart-io`](uart-io/) | Asks for a name and an age over the UART | board only | interactive |
| [`xip-test`](xip-test/) | Runs code from the SPI flash and compares it with RAM1 | `RUN_CYCLES=1000000` | `XIP ram=0efff9dc xip=0efff9dc ok` |

The pulse programs need a SoC built for their interface: `QPE_IF=COP` (the default) for the COP API, `QPE_IF=MMIO` for the MMIO one.

## Writing a Program

A folder with the sources and a Makefile that names the program and includes the shared rules:

```Makefile
COMMON_DIR = ../common
APP_EXE = my-program
include $(COMMON_DIR)/common.mk
```

| Variable | Default |
|----------|---------|
| `COMMON_DIR` | `../common`; every path to the shared code goes through it |
| `APP_SRC` | every `*.c`, `*.cpp`, `*.s` and `*.S` in the folder, plus `STARTUP` and `SYSCALLS` |
| `STARTUP` | `$(COMMON_DIR)/crt0.S` |
| `SYSCALLS` | `$(COMMON_DIR)/syscalls.c` |
| `LDSCRIPT` | `$(COMMON_DIR)/soc.ld` |
| `RISCV_GCC_OPTS` | `-Os`, linked with `LDSCRIPT`, newlib and section garbage collection |

**Startup:** `crt0.S` clears `.bss`, sets `sp` to the top of RAM1 and `gp`, and calls `main`; if `main` returns, it loops forever. The program is loaded whole into RAM1, so `.data` needs no copy. The boot ROM leaves the UART at 115200 baud.

**Size:** RAM1 holds 32 KB, code, data and stack together. newlib's full `printf` alone is larger, so a program that uses `printf` adds `-specs=nano.specs` (newlib-nano) to `RISCV_GCC_OPTS`; `hello-world` shows the line. newlib-nano's `printf` leaves out `%f` unless the link adds `-u _printf_float`.

**Without newlib's stdio:** list the sources in `APP_SRC` and leave out `SYSCALLS`, e.g. `APP_SRC = main.c $(COMMON_DIR)/leaf.c $(COMMON_DIR)/qpe.c $(STARTUP)`, and print with `uart_puts`. The pulse programs do this to stay under 2 KB.

**RAM0:** data placed there with `__attribute__((section(".ram0")))` is neither loaded nor cleared. See the [memory map](../../docs/README.md#memory-map).

## Shared Code (`common/`)

| File | Contents |
|------|----------|
| `common.mk` | Build rules |
| `soc.ld` | Linker script: code, data and stack in RAM1, `.ram0` (`NOLOAD`) in RAM0 |
| `crt0.S` | Startup code |
| `syscalls.c` | newlib system calls: `_write` and `_read` on the UART, `_sbrk` for the heap |
| `leaf.c`/`leaf.h` | UART (`uart_init`, `uart_putchar`, `uart_getchar`, `uart_puts`, ...), cycle counter and delays, number conversion, memory map |
| `gpio.c`/`gpio.h` | GPIO, one call per register; see [GPIO](../../docs/README.md#gpio) |
| `qpe.c`/`qpe.h` | Pulse generator, COP interface; see [QPE](../../docs/README.md#pulse-generator-qpe) |
| `qpe_mmio.c`/`qpe_mmio.h` | Pulse generator, MMIO interface |
