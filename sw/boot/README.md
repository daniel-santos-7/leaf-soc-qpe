# Boot ROM

The bootloader in the SoC's 512 B boot ROM at `0x00001000`, where the CPU starts after reset. It
loads a program over the UART into RAM0 or RAM1 and jumps to it.

| File | Contents |
|------|----------|
| `start.S` | Command loop, load protocol and trap handler |
| `crc.S` | `crc8_update` |
| `../asm/common/uart.S` | `uart_set_baud`, `uart_read`, `uart_write` (blocking, by polling `STAT`) |
| `Makefile` | Builds `boot.elf`, `boot.bin` and `boot.debug` (disassembly) |
| `../utils/boot.py` | Turns `boot.bin` into the VHDL package `boot_pkg.vhd`, run by `sw/Makefile` |

## Startup

At reset the bootloader points `mtvec` at its trap handler and sets the UART divider to 868
(`0x364`), 115200 baud at 100 MHz. It does not set a stack pointer or clear memory. It then waits
for a command.

## Protocol

### Serial Line

UART, 115200 baud at 100 MHz, 8 data bits LSB first, no parity, 1 stop bit (8N1), no flow control.
Every message is a whole number of bytes. The bootloader never sends anything on its own: it only
answers, with one byte.

| Byte | Name | Direction | Meaning |
|------|------|-----------|---------|
| `0x4C` (`L`) | `RAM1_LOAD_CMD` | host → SoC | Load a program into RAM1 (`0x90000000`) |
| `0x4A` (`J`) | `RAM1_JUMP_CMD` | host → SoC | Jump to `0x90000000` |
| `0x6C` (`l`) | `RAM0_LOAD_CMD` | host → SoC | Load a program into RAM0 (`0x80000000`) |
| `0x6A` (`j`) | `RAM0_JUMP_CMD` | host → SoC | Jump to `0x80000000` |
| `0x06` | `ACK` | SoC → host | Command accepted, or part received with a correct CRC |
| `0x15` | `NAK` | SoC → host | Unknown command, or part received with a wrong CRC |

### Commands

The bootloader waits for one command byte at a time and answers each with one byte. A command that
completes leaves the bootloader waiting for the next one, except a jump, which hands the CPU to the
program.

#### `RAM1_LOAD_CMD`: `0x4C` (`L`)

Loads a program into RAM1, at `0x90000000`.

| Step | Host sends | SoC answers |
|------|------------|-------------|
| 1 | `4C` | `ACK` |
| 2 | the [load sequence](#load-sequence): size, blocks and remainder, each with its CRC-8 | `ACK` or `NAK` per part |

At the end the bootloader waits for a command; the program does not start until a
`RAM1_JUMP_CMD`. The size must be 1 to 32768 bytes.

#### `RAM1_JUMP_CMD`: `0x4A` (`J`)

Starts the program in RAM1.

| Step | Host sends | SoC answers |
|------|------------|-------------|
| 1 | `4A` | `ACK` |

The bootloader writes `ACK` into the UART and jumps to `0x90000000` at once, so the `ACK` goes out
while the program is already running. The jump does not check that a program was loaded: it also
starts a program that was already in RAM1, and it runs whatever RAM1 holds otherwise.

#### `RAM0_LOAD_CMD`: `0x6C` (`l`)

Loads a program into RAM0, at `0x80000000`, exactly as `RAM1_LOAD_CMD` does for RAM1. The size must
be 1 to 1024 bytes, and the program must be linked at `0x80000000` and leave room for its stack.

#### `RAM0_JUMP_CMD`: `0x6A` (`j`)

Starts the program in RAM0, at `0x80000000`, exactly as `RAM1_JUMP_CMD` does for RAM1. RAM0 is not
cleared at reset, so a jump without a load runs whatever it holds.

#### Any other byte

Answered with `NAK` and dropped; the bootloader keeps waiting for a command. A host can use this to
check that the bootloader is waiting for a command: any byte that is not a command must come back as
`NAK`. During a load the same byte is taken as data instead.

#### State at the jump

When a jump starts a program:

- `pc` is the base of the RAM; `sp` is not set, so the program's startup code sets it, and `ra`
  does not lead back to the bootloader, so the program must not return;
- `mtvec` still points at the bootloader's [trap handler](#trap-handler), and interrupts are disabled
  (`mstatus.MIE` = 0, as at reset);
- the UART runs at 115200 baud (divider 868), and the jump's `ACK` may still be in its TX FIFO;
- the other registers hold what the bootloader left in them.

### Load Sequence

After the `ACK` to a load command, the host sends the image in parts. Each part is a run of data
bytes followed by one CRC-8 byte over those bytes, computed from 0. The bootloader answers each part
with `ACK` or `NAK`:

| Part | Data bytes | On `ACK` | On `NAK` |
|------|------------|----------|----------|
| Size | 4: the image size in bytes, little-endian | Go to the first block | Send the size again |
| Block | 1024 | Go to the next block | Send the same block again |
| Remainder | `size mod 1024`, only if not zero | Back to the command loop | Send the remainder again |

There are `size / 1024` blocks (rounded down); after the last part the bootloader returns to the
command loop. The bytes are stored in order from the RAM's base address as they arrive, before the
CRC is checked, so a resent part simply overwrites the same addresses. The size is stored at the
base too and is overwritten by the image.

The host must wait for the answer to each part before sending the next one. Within a part it can
send the bytes back to back: the bootloader handles each byte well within one byte time.

Loading 2500 bytes (`0x9C4`) into RAM1:

| Host sends | SoC answers |
|------------|-------------|
| `4C` | `06` |
| `C4 09 00 00`, CRC `C8` | `06` |
| bytes 0–1023, CRC | `06` |
| bytes 1024–2047, CRC | `06` |
| bytes 2048–2499, CRC | `06` |
| `4A` | `06`, then the program runs |

### Errors and Recovery

The bootloader has no timeout, does not check the size and does not echo. It counts bytes, so a
byte lost or added on the line shifts every later byte. A lost byte makes the host's CRC byte count
as data: the bootloader keeps waiting for more bytes and the host sees no answer. An added byte ends
the part one byte early, and the answer arrives while the host is still sending. The simplest way
out is a reset. Without one, the host can send filler bytes (`0x00`, for instance) one at a time until an
answer arrives, which ends the current part: after a `NAK` it sends that part again; an `ACK` means
the part was accepted with filler in it, so the host finishes the load and loads again.

The size must be non-zero and fit in the RAM (32 KB for RAM1, 1 KB for RAM0, stack included); a
size of 0 or one that does not fit writes outside the RAM ([#34](https://github.com/daniel-santos-7/leaf-soc-qpe/issues/34)).
A program for RAM0 must be linked at `0x80000000`.

### CRC-8

Polynomial `0x07` (x⁸ + x² + x + 1), initial value `0x00`, MSB first, no reflection and no final
XOR (CRC-8/SMBUS). The check value of the ASCII string `123456789` is `0xF4`.

```c
uint8_t crc8_update(uint8_t byte, uint8_t crc)
{
    crc ^= byte;
    for (int i = 0; i < 8; i++)
        crc = (crc & 0x80) ? (crc << 1) ^ 0x07 : crc << 1;
    return crc;
}
```

## Trap Handler

On a trap, the bootloader prints `!` followed by `mcause`, `mepc` and `mtval` in hex, each preceded
by a space, and a newline, then goes back to the command loop without a reset. A jump to an address
that holds no code, such as the UART, prints:

```
! 00000001 10000000 10000000
```

The handler stays installed after a jump, so a program that does not write `mtvec` reports its
traps the same way.

## Building

```bash
make -C sw/boot   # boot.elf, boot.bin and boot.debug
make -C sw boot   # the same, then boot_pkg.vhd
make boot         # from the repository root: the same, then copies boot_pkg.vhd to rtl/soc/ if it changed
```

`sw/utils/boot.py <binary> <size>` writes `boot_pkg.vhd`, which holds the image as 32-bit words;
`sw/Makefile` runs it with the ROM size, 512. It fails if the binary is larger than the ROM or not a
multiple of 4 bytes, and the make then deletes `boot_pkg.vhd`, so nothing is copied to `rtl/soc/`. All 128 words of the ROM are in
use, so new code has to replace old.

The host side of the protocol for RAM1 is `sw/utils/load_bin.py` (`make -C sw upload`).
