# :computer: Software

Software for the Leaf SoC:

| Folder | Contents |
|--------|----------|
| [`boot/`](boot/) | Bootloader in the boot ROM |
| [`asm/`](asm/README.md) | Assembly programs, with shared code in `asm/common/` |
| [`c/`](c/README.md) | C programs, with startup code and drivers in `c/common/` |
| [`coremark/`](coremark/) | CoreMark benchmark port |
| [`utils/`](utils/) | Host scripts: `load_bin.py`, the host side of the UART upload, and `boot.py`, which turns the boot ROM image into VHDL |

## Boot ROM (`boot/`)

The bootloader in the SoC's boot ROM: UART loader and trap handler. `make boot` here builds it into `boot/boot_pkg.vhd`, and `make boot` from the repository root also copies that to `rtl/soc/`; [its README](boot/README.md) describes the protocol.

## Programs

The [assembly](asm/README.md) and [C](c/README.md) READMEs list every program with how to run it and what it prints, and explain how to write a new one. `make` in `asm/` or `c/` builds every program in that folder.

## Toolchain

The programs build with the [RISC-V GNU toolchain](https://github.com/riscv-collab/riscv-gnu-toolchain) (`riscv32-unknown-elf-*`, newlib), configured for the core:

```bash
./configure --prefix=/opt/riscv --with-arch=rv32i --with-abi=ilp32
make
```

Put `/opt/riscv/bin` on the `PATH`.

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
