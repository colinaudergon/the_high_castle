"""Export schematic and PCB PDFs for every KiCad project in the repo.

Usage: python utils/export_pdfs.py
Output: export/<project name>/pdf/<name>_schematic.pdf and <name>_pcb.pdf
"""
import shutil
import subprocess
import sys
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
EXPORT_ROOT = REPO_ROOT / "doc"/ "export"
EXCLUDED_DIR_NAMES = {"templates", ".history", ".venv", "node_modules"}
PCB_LAYERS = "F.Cu,B.Cu,F.Silkscreen,B.Silkscreen,Edge.Cuts"
DEFAULT_KICAD_CLI = Path(r"C:\Program Files\KiCad\10.0\bin\kicad-cli.exe")


def find_kicad_cli() -> str:
    kicad_cli_on_path = shutil.which("kicad-cli")
    if kicad_cli_on_path:
        return kicad_cli_on_path
    if DEFAULT_KICAD_CLI.exists():
        return str(DEFAULT_KICAD_CLI)
    sys.exit("kicad-cli not found: add it to PATH or edit DEFAULT_KICAD_CLI")


def find_project_files() -> list[Path]:
    return sorted(
        project_file
        for project_file in REPO_ROOT.rglob("*.kicad_pro")
        if not EXCLUDED_DIR_NAMES.intersection(project_file.parts)
    )


def run_kicad_cli(arguments: list[str]) -> None:
    subprocess.run(arguments, check=True, capture_output=True, text=True)


def export_project(kicad_cli: str, project_file: Path) -> None:
    project_dir, project_name = project_file.parent, project_file.stem
    output_dir = EXPORT_ROOT / project_name / "pdf"
    output_dir.mkdir(parents=True, exist_ok=True)

    schematic_file = project_dir / f"{project_name}.kicad_sch"
    pcb_file = project_dir / f"{project_name}.kicad_pcb"
    if not schematic_file.exists() or not pcb_file.exists():
        sys.exit(f"Missing schematic or PCB next to {project_file}")

    run_kicad_cli([
        kicad_cli, "sch", "export", "pdf", str(schematic_file),
        "-o", str(output_dir / f"{project_name}_schematic.pdf"),
    ])
    run_kicad_cli([
        kicad_cli, "pcb", "export", "pdf", str(pcb_file),
        "-o", str(output_dir / f"{project_name}_pcb.pdf"),
        "-l", PCB_LAYERS, "--mode-multipage", "--include-border-title",
    ])
    print(f"exported {project_name} -> {output_dir}")


def main() -> None:
    kicad_cli = find_kicad_cli()
    for project_file in find_project_files():
        export_project(kicad_cli, project_file)


if __name__ == "__main__":
    main()
