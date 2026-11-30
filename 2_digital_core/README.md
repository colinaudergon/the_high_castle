
Build:

vivado -mode batch -source build.tcl -log log/vivado.log -journal log/vivado.jou


## ALU Functions

Selected through a demux 

| N | Q2 | Q1 | Q0 | Function |
|---|----|----|----|----------|
| 0 | 0  | 0  | 0  | AND      |
| 1 | 0  | 0  | 1  | NAND     |
| 2 | 0  | 1  | 0  | OR       |
| 3 | 0  | 1  | 1  | NOR      |
| 4 | 1  | 0  | 0  | XOR      |
| 5 | 1  | 0  | 1  | XNOR     |
| 6 | 1  | 1  | 0  | ADD      |
| 7 | 1  | 1  | 1  | SUB      |



## Loading images from SD card

Idea:
Loading a set of images from the SD card.

This means that the system needs precise Hsync and Vsync, as well as blanking.
This is an idea to explore later on.

The brightness could be mapped to R/G/B values.
Images could be cycled through (making low frame rate video possible).
The images could be routed through the effect bus?.



                 Zynq-7000
┌──────────────────────────────────────┐
│                                      │
│  Processing System                   │
│                                      │
│  ┌──────────────┐                    │
│  │ ARM Cortex-A9│                    │
│  │              │                    │
│  │ FatFs        │                    │
│  │              │                    │
│  │ Read SD card │                    │
│  └──────┬───────┘                    │
│         │                            │
│         │ Data                       │
│         ▼                            │
│  ┌──────────────┐                    │
│  │ DDR3 Memory  │                    │
│  └──────┬───────┘                    │
│         │                            │
│         │ AXI                        │
│         ▼                            │
│  ┌────────────────────────────────┐  │
│  │ Programmable Logic             │  │
│  │                                │  │
│  │       AXI Interface            │  │
│  │              │                 │  │
│  │              ▼                 │  │
│  │       VHDL Core                │  │
│  │                                │  │
│  └────────────────────────────────┘  │
│                                      │
└──────────────────────────────────────┘


