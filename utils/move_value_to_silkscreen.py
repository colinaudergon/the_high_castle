"""Move every footprint Value property from F.Fab to F.SilkS in a KiCad PCB file.

Usage: python move_value_to_silkscreen.py path/to/board.kicad_pcb
"""
import re
import sys
from pathlib import Path

VALUE_PROPERTY_ON_FRONT_FAB = re.compile(
    r'(\(property "Value" "[^"]*"\r?\n\s*\(at [^\r\n]*\r?\n\s*\(layer ")F\.Fab(")'
)


def main():
    if len(sys.argv) != 2:
        sys.exit("Usage: python move_value_to_silkscreen.py path/to/board.kicad_pcb")
    pcb_path = Path(sys.argv[1])
    if not pcb_path.is_file():
        sys.exit(f"File not found: {pcb_path}")

    pcb_text = pcb_path.read_text(encoding="utf-8")
    updated_text, moved_count = VALUE_PROPERTY_ON_FRONT_FAB.subn(r"\1F.SilkS\2", pcb_text)
    pcb_path.write_text(updated_text, encoding="utf-8", newline="")
    print(f"Moved {moved_count} Value propert{'y' if moved_count == 1 else 'ies'} to F.SilkS in {pcb_path}")


if __name__ == "__main__":
    main()
