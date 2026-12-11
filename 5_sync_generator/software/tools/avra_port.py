"""Convert main.asm (avrasm2 syntax) into a file that avra can assemble.

Usage: python3 avra_port.py <input.asm> <output.asm>

Removes /* */ and // comments, turns "#define NAME r<N>" into ".def" and
"#define NAME <expr>" into ".equ NAME = (<expr>)". The original source is not modified.
"""
import re
import sys

source = open(sys.argv[1], encoding="latin-1").read()
source = re.sub(r"/\*.*?\*/", "", source, flags=re.S)
register_aliases = {}
output_lines = []
for line in source.split("\n"):
    line = re.sub(r"//.*$", "", line.rstrip("\r"))
    match = re.match(r"\s*#define\s+(\w+)\s+(.*)$", line)
    if match:
        name, value = match.group(1), match.group(2).strip()
        # avra has no floating point; divide first to avoid 32-bit overflow
        value = value.replace("F_CPU*2.54/1000000", "F_CPU/100*254/1000000")
        if re.fullmatch(r"r\d+", value):
            register_aliases[name] = value
            line = ".def %s = %s" % (name, value)
        elif value in register_aliases:
            register_aliases[name] = register_aliases[value]
            line = ".def %s = %s" % (name, register_aliases[value])
        elif value:
            line = ".equ %s = (%s)" % (name, value)
        else:
            line = ""
    output_lines.append(line)
open(sys.argv[2], "w").write("\n".join(output_lines))
