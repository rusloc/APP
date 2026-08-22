#!/usr/bin/env python3
"""
Scaffold a dbt Core project targeting Microsoft Fabric Warehouse from the skill's assets.

Usage:
    python scaffold_project.py <project_name> [--dest <dir>] [--force]

- project_name must be a valid dbt project / profile name: lowercase letters, digits, underscores.
- Copies every file under ../assets into <dest>/<project_name> (default: current directory),
  replacing the placeholder __PROJECT_NAME__ in text files.
- Refuses to overwrite an existing non-empty directory unless --force is given.
"""
from __future__ import annotations

import argparse
import re
import shutil
import sys
from pathlib import Path

PLACEHOLDER = "__PROJECT_NAME__"
TEXT_SUFFIXES = {".yml", ".yaml", ".sql", ".md", ".txt", ".json", ".example", ".gitignore",
                 ".gitattributes", ".sqlfluff", ".sqlfluffignore", ".gitkeep", ""}


def valid_name(name: str) -> bool:
    return re.fullmatch(r"[a-z][a-z0-9_]*", name) is not None


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("project_name")
    p.add_argument("--dest", default=".", help="parent directory for the new project (default: cwd)")
    p.add_argument("--force", action="store_true", help="write into an existing non-empty directory")
    args = p.parse_args()

    name = args.project_name
    if not valid_name(name):
        print(f"error: '{name}' is not a valid dbt project name (use lower_snake_case, start with a letter)")
        return 2

    assets = Path(__file__).resolve().parent.parent / "assets"
    if not assets.is_dir():
        print(f"error: assets directory not found at {assets}")
        return 2

    target = Path(args.dest).resolve() / name
    if target.exists() and any(target.iterdir()) and not args.force:
        print(f"error: {target} exists and is not empty (use --force to proceed)")
        return 2
    target.mkdir(parents=True, exist_ok=True)

    written = 0
    for src in assets.rglob("*"):
        if src.is_dir():
            continue
        rel = src.relative_to(assets)
        dst = target / rel
        dst.parent.mkdir(parents=True, exist_ok=True)
        if src.suffix in TEXT_SUFFIXES or src.name.startswith("."):
            content = src.read_text(encoding="utf-8").replace(PLACEHOLDER, name)
            dst.write_text(content, encoding="utf-8", newline="\n")
        else:
            shutil.copy2(src, dst)
        written += 1

    print(f"Scaffolded '{name}' at {target} ({written} files)")
    print()
    print("Next steps:")
    print(f"  cd {target}")
    print("  python -m venv .venv && .venv\\Scripts\\Activate.ps1   (Windows)   |  source .venv/bin/activate (mac/linux)")
    print("  pip install -r requirements.txt")
    print("  copy .env.example .env   and fill FABRIC_SQL_HOST / FABRIC_WAREHOUSE_DEV")
    print("  copy profiles.yml.example ~/.dbt/profiles.yml")
    print("  az login --tenant <tenant-id>")
    print("  dbt deps && dbt debug")
    print("  git init && pre-commit install")
    return 0


if __name__ == "__main__":
    sys.exit(main())
