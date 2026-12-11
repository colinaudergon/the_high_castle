# The High Castle

A graphic processor inspired by the [LZX Fortress](https://lzxindustries.net/modules/fortress).

## Architecture

| # | Block | Description |
|---|-------|-------------|
| 1 | ADC | 8-bit comparator-based ADC using a priority encoder. |
| 2 | Digital core | Delay line, ALU and palette mapping, implemented on FPGA. See below. |
| 3 | DACs | Three 3-bit DACs, one per color channel. |
| 4 | Clock VCO | Horizontal and vertical rate square wave VCO |
| 5 | Sync generator | PAL Sync generator with external video input|

## Circuit design references

- The ADC design is based on the [Castle ADC](https://lzxindustries.net/modules/castle-000-adc).
- The clock VCO is based on the [Castle Clock VCO](https://lzxindustries.net/modules/castle-010-clock-vco).
- The DAC design is based on the [Castle DAC](https://lzxindustries.net/modules/castle-001-dac).
- The sync generator is based on the [Cadet 1](https://github.com/lzxindustries/lzxdocs/tree/master/static/pdf/cadet-i-sync-generator)
- 
### Digital core

| Block | Description |
|-------|-------------|
| Delay line | Shift-register-based delay line. |
| ALU | 3-channel, 4-bit ALU: AND, NAND, OR, NOR, XOR, XNOR. |
| Palette mapping | RGB palette mapper controlled by 3 bits, inspired by the Fortress palette mapper. |

## Repository layout

```
the_high_castle/
├── 1_adc/                     KiCad project of the ADC block
├── 2_digital_core/            FPGA core (Zybo / Zynq-7000) for the delay line, ALU and palette mapping
│   ├── src/                   VHDL sources (alu.vhd, palette_encoder.vhd, high_castle_top.vhd, components/)
│   ├── test/                  VHDL testbenches
│   ├── constraints/           FPGA constraints (zybo.xdc)
│   ├── doc/                   Palette reference material and delay line diagrams
│   ├── build.tcl              Vivado build script
│   └── README.md              Build instructions and ALU function table
├── doc/work_files/            Video synth system design (drawio) and block diagram
├── hw_common/lib/             Shared KiCad symbol library (the_high_castle.kicad_sym)
└── utils/                     Helper circuits and scripts, not part of the core architecture
    ├── move_value_to_silkscreen.py   KiCad script: moves footprint values to silkscreen
    ├── resize_footprint_text.py      KiCad script: resizes footprint text
    ├── scaler/                       Scaler circuit (notes, simulation, README)
    └── templates/high_castle/        KiCad project template and metadata (meta/info.html)
```