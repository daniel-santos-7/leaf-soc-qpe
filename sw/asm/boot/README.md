# Boot ROM

The bootloader in the SoC's 512 B boot ROM at `0x00001000`, where the CPU starts after reset. It
loads a program over the UART into RAM0 or RAM1 and jumps to it.

| File | Contents |
|------|----------|
| `start.S` | Command loop, load protocol and trap handler |
| `crc.S` | `crc8_update` |
| `../common/uart.S` | `uart_set_baud`, `uart_read`, `uart_write` (blocking, by polling `STAT`) |
| `boot.py` | Turns `boot.bin` into the VHDL package `boot_pkg.vhd` |
| `Makefile` | Builds `boot.elf`, `boot.bin`, `boot.debug` (disassembly) and `boot_pkg.vhd` |

## Startup

At reset the bootloader points `mtvec` at its trap handler and sets the UART divider to 868
(`0x364`), 115200 baud at 100 MHz. It does not set a stack pointer or clear memory. It then waits
for a command.

## Commands

The host sends one command byte at a time. Every reply is one byte: `ACK` (`0x06`) or `NAK`
(`0x15`).

| Command | Byte | Action |
|---------|------|--------|
| `RAM1_LOAD_CMD` | `0x4C` (`L`) | Load a program into RAM1 (`0x90000000`) |
| `RAM1_JUMP_CMD` | `0x4A` (`J`) | Answer `ACK` and jump to `0x90000000` |
| `RAM0_LOAD_CMD` | `0x6C` (`l`) | Load a program into RAM0 (`0x80000000`) |
| `RAM0_JUMP_CMD` | `0x6A` (`j`) | Answer `ACK` and jump to `0x80000000` |

Any other byte is answered with `NAK` and ignored. A load ends back in the command loop: the host
sends the jump command to start the program.

## Load Protocol

After a load command the bootloader answers `ACK`, then takes:

1. **Size:** the image size in bytes, 4 bytes little-endian, followed by their CRC-8. `ACK`
   accepts it; on `NAK` the host sends the size and CRC again.
2. **Blocks:** the image in 1024-byte blocks, each followed by its CRC-8. `ACK` accepts the block;
   on `NAK` the host sends the same block again.
3. **Remainder:** if the size is not a multiple of 1024, the last `size mod 1024` bytes, followed
   by their CRC-8, with the same `ACK`/`NAK` rule.

The image is written from the RAM's base address, in order. Each CRC covers only the bytes of its
own part (size, block or remainder) and starts from 0.

The bootloader does not check the size: it must be non-zero and fit in the RAM (32 KB for RAM1,
1 KB for RAM0, stack included). A program for RAM0 must be linked at `0x80000000`.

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
make -C sw/asm/boot      # boot.elf, boot.bin, boot.debug and boot_pkg.vhd
make boot                # from the repository root: also copies boot_pkg.vhd to rtl/soc/ if it changed
```

`boot.py <binary> <size>` writes `boot_pkg.vhd`, which holds the image as 32-bit words. It fails if
the binary is larger than the ROM or not a multiple of 4 bytes. All 128 words of the ROM are in
use, so new code has to replace old.

The host side of the protocol for RAM1 is `sw/utils/load_bin.py` (`make -C sw upload`).
