# `leaf_soc` IOs

Ports of the `leaf_soc` entity (`rtl/soc/leaf_soc.vhd`), with `OUT_RES_BITS = 10` and `GPIO_WIDTH = 8`.

| Group | Port | Dir. | Bits | Function |
|---|---|---|---|---|
| System | `clk` | in | 1 | system clock |
| | `rst_n` | in | 1 | reset, active low (synchronized in `wb_syscon`) |
| UART | `rx` | in | 1 | serial receive |
| | `tx` | out | 1 | serial transmit |
| Pulses (QPE) | `sig_i` | out | 10 | I sample (from the generator while `active = 1`, otherwise `dac_dat`), registered: 1 cycle of latency, 0 in reset |
| | `sig_q` | out | 10 | Q sample (likewise) |
| | `active` | out | 1 | generator emitting a pulse, aligned with the samples; for integration and test only, not taken to a pad |
| | `dac_clk` | out | 1 | DAC sampling clock: inverted `clk`, rises in the middle of the data eye |
| External DAC input | `dac_dat` | in | 10 | value put on `sig_i` and `sig_q` while `active = 0`, sampled on the rising edge of `clk` |
| SPI (XIP / debug) | `sclk_i` | in | 1 | SCK from the debug host (slave role) |
| | `sclk_o` | out | 1 | SCK driven by the SoC (master role, XIP) |
| | `sclk_oe` | out | 1 | 1 = the SoC drives SCK (master) |
| | `cs_n_i` | in | 1 | `CS#` from the debug host (slave) |
| | `cs_n_o` | out | 1 | `CS#` driven by the SoC to the flash (master) |
| | `cs_n_oe` | out | 1 | 1 = the SoC drives `CS#`; the board uses it to enable the flash |
| | `mosi_i` | in | 1 | MOSI from the debug host (slave) |
| | `mosi_o` | out | 1 | MOSI driven by the SoC to the flash (master) |
| | `mosi_oe` | out | 1 | 1 = the SoC drives MOSI (master) |
| | `miso_i` | in | 1 | MISO from the flash (master) |
| | `miso_o` | out | 1 | MISO driven by the SoC to the host (slave) |
| | `miso_oe` | out | 1 | 1 = the SoC drives MISO (slave, only with `CS#` low) |
| GPIO | `gpio_i` | in | 8 | value read from the pins |
| | `gpio_o` | out | 8 | value written to the pins |
| | `gpio_oe` | out | 8 | output enable, per bit |

## Totals

- Port signals: 25 input bits and 47 output bits, 72 in total.
- Physical pads, counting each `_i`/`_o`/`_oe` trio as one bidirectional pad: 4 for system and UART, 21 for pulses (`sig_i`, `sig_q` and `dac_clk`; `active` does not go to a pad), 10 for the external DAC, 4 for SPI and 8 for GPIO, 47 pads in total.

There is no tri-state inside the SoC: the SPI and GPIO pins come out split into `_i`/`_o`/`_oe`, and the pads or the board resolve them. The SPI port's role (master to the flash or slave to the debug host) comes from the `EN` bit of the XIP configuration register, at `0x20FFFFFC`.
