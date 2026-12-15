"""Every Python script without a .py suffix is named in pyproject.toml.

ruff skips such a file when it walks a folder and still reports that all
checks passed, and a bare `mypy` checks only the files pyproject.toml names,
so a script missing from either list goes unchecked (python-standards PY-3
and PY-5).
"""

import subprocess
import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def python_scripts(root: Path, files: list[str]) -> list[str]:
    """Returns the files without a .py suffix whose first line is a Python
    shebang."""
    found = []
    for name in files:
        path = root / name
        if path.suffix == ".py" or not path.is_file():
            continue
        with path.open("rb") as source:
            first = source.readline()
        if first.startswith(b"#!") and b"python" in first:
            found.append(name)
    return sorted(found)


def tracked() -> list[str]:
    result = subprocess.run(
        ["git", "ls-files", "-z"],
        cwd=ROOT,
        capture_output=True,
        check=True,
    )
    return [name for name in result.stdout.decode().split("\0") if name]


def settings() -> dict:
    return tomllib.loads((ROOT / "pyproject.toml").read_text())


def test_a_script_with_a_python_shebang_is_found(tmp_path: Path) -> None:
    (tmp_path / "tool").write_text("#!/usr/bin/env python3\nprint(1)\n")
    (tmp_path / "other").write_text("#!/bin/sh\necho 1\n")
    (tmp_path / "module.py").write_text("#!/usr/bin/env python3\n")
    assert python_scripts(tmp_path, ["tool", "other", "module.py"]) == ["tool"]


def test_ruff_names_every_python_script() -> None:
    named = settings()["tool"]["ruff"]["extend-include"]
    missing = [name for name in python_scripts(ROOT, tracked()) if name not in named]
    assert missing == [], "add these to [tool.ruff] extend-include"


def test_mypy_names_every_python_script() -> None:
    named = settings()["tool"]["mypy"]["files"]
    missing = [name for name in python_scripts(ROOT, tracked()) if name not in named]
    assert missing == [], "add these to [tool.mypy] files"
