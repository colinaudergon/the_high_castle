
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


