# The High Castle

A graphic processor inspired by the [LZX Fortress](https://lzxindustries.net/modules/fortress).

## Architecture

| # | Block | Description |
|---|-------|-------------|
| 1 | ADC | 8-bit comparator-based ADC using a priority encoder. |
| 2 | Delay line | Shift-register-based delay line. |
| 3 | ALU | 3-channel, 4-bit ALU: AND, NAND, OR, NOR, XOR, XNOR. |
| 4 | Palette mapping | RGB palette mapper controlled by 3 bits, inspired by the Fortress palette mapper. |
| 5 | DACs | Three 3-bit DACs, one per color channel. |

## Repository layout

- `src/` – VHDL sources for the ALU, delay line and palette mapping.
- `1_adc/` – documentation and hardware design of the ADC.
- `2_delay_line/`, `3_alu/`, `4_palette_mapping/` – documentation (`4_palette_mapping/doc/` holds the palette reference material).
- `5_dacs/` – documentation and hardware design of the DACs.
- `utils/` – folder containing utils circuit and modules, that are necessary to the behavior of the synth, but not part of the specific architecture of the project 
