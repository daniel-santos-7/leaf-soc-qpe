# Assembly Programs

RV32I assembly programs for the Leaf SoC, linked at the start of RAM1 (`0x90000000`) without a C library.

## Building

```bash
make                # every program
make hello-world    # one program
make clean          # every program
make list           # the program names
```

Each program folder has its own Makefile, so `make -C hello-world` works too. It produces `hello-world.elf`, `hello-world.bin` (what the SoC loads) and `hello-world.debug` (the disassembly).

## Programs

Run from the repository root with `make run PROGRAM=sw/asm/<name>/<name>.bin`, plus the options listed. Without `PROGRAM`, `make run` runs `hello-world`.

| Program | Description | Options | Expected output |
|---------|-------------|---------|-----------------|
| [`coll-test`](coll-test/) | Counts into RAM0 in a tight loop while the testbench rewrites the loop's instruction in RAM1 through the debug bridge: a store and a fetch on the same RAM1 word | `COLL=1` | `COLL ok`, from the testbench |
| [`gpio-test`](gpio-test/) | GPIO registers | | `GPIO asm ok` |
| [`hello-world`](hello-world/) | Prints a line over the UART | | `Hello World!` |
| [`iq-pulse`](iq-pulse/) | One DRAG-corrected I/Q pulse through the QPE CSRs | | pulses only |
| [`pulse-gen`](pulse-gen/) | Menu-driven pulse generator: π, π/2 and readout pulses | board | interactive |
| [`qpe-pulse-test`](qpe-pulse-test/) | Pulse samples check, COP interface | `SAMPLES=1` | 201 samples in the CSV, 184 non-zero |
| [`qpe-pulse-test-mmio`](qpe-pulse-test-mmio/) | The same samples through the MMIO interface | `QPE_IF=MMIO SAMPLES=1` | as `qpe-pulse-test` |
| [`qpe-test`](qpe-test/) | QPE CSRs and `qpe.wait` | | `QPE ok`; `QPE fail <n>` names the failed case |
| [`rabi`](rabi/) | Rabi amplitude sweep | | pulses only, no UART |
| [`rabi-env`](rabi-env/) | Envelope duration sweep | | pulses only, no UART |
| [`ramsey`](ramsey/) | Two-pulse Ramsey sequence sweeping `DELAY` | | pulses only, no UART |
| [`trap-test`](trap-test/) | Jumps to the UART to make the boot ROM's trap handler print | `TRAP=1` | `TRAP ok`, from the testbench |

`SAMPLES=1` writes every pulse sample to `waves/<program>.csv`, so the pulse programs can be checked or plotted there. The pulse programs need a SoC built for their interface: `QPE_IF=COP` (the default) for the `qpe.*` macros, `QPE_IF=MMIO` for `qpe_mmio.*`.

## Writing a Program

A folder with the sources and a Makefile:

```Makefile
COMMON_DIR = ../common
APP_EXE  = my-program
APP_SRC  = start.S

RISCV_GCC_OPTS = -nostartfiles -nostdlib -Ttext 0x90000000 -march=$(MARCH) -mabi=$(MABI) -O0

include $(COMMON_DIR)/common.mk
```

Every program here sets `RISCV_GCC_OPTS` that way: the code starts at `0x90000000` and the first instruction of the first source in `APP_SRC` runs first, with `_start` as the conventional label. Nothing runs before it:

- `sp` is not set: a program that calls functions which use the stack sets it, usually to the top of RAM1 (`li sp, 0x90008000`);
- the UART is already at 115200 baud, set by the boot ROM;
- `mtvec` points at the boot ROM's trap handler, which prints `! mcause mepc mtval` on a trap.

The program should end in a loop (`wfi` and a jump back, for instance), since there is nothing to return to.

Without `RISCV_GCC_OPTS`, `common.mk` builds with `-Os` and links with `common/soc.ld` and newlib; `APP_SRC` defaults to every `*.s` and `*.S` in the folder.

## Shared Code (`common/`)

Include files are pulled in with `.include "../common/<file>"`; `uart.S` is added to `APP_SRC` as `$(COMMON_DIR)/uart.S`.

| File | Contents |
|------|----------|
| `common.mk` | Build rules |
| `soc.inc` | Memory map, sizes and UART register offsets |
| `uart.S` | `uart_set_baud`, `uart_read`, `uart_write`: blocking, by polling the UART status |
| `gpio.inc` | GPIO macros, one per register; they use `t6` for the base. See [GPIO](../../docs/README.md#gpio) |
| `qpe.inc` | Pulse generator macros, COP interface: `qpe.ftw`, `qpe.amp`, ... take a register number, plus `qpe.trigger` and `qpe.wait`. See [QPE](../../docs/README.md#pulse-generator-qpe) |
| `qpe_mmio.inc` | Pulse generator macros, MMIO interface |
| `soc.ld` | Linker script, used only when a program keeps the default `RISCV_GCC_OPTS` |
