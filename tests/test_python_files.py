"""pyproject.toml names every Python file that ruff and mypy must check.

ruff skips a script without a .py suffix when it walks a folder and still
reports that all checks passed, and a bare `mypy` checks only the files and
folders pyproject.toml names, so a script missing from either list goes
unchecked (python-standards PY-3 and PY-5). mypy's list names folders, so a
new .py file in a named folder is checked without an edit here.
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


def outside_named_folders(files: list[str], named: list[str]) -> list[str]:
    """Returns the .py files that no folder in `named` holds. A .py file
    named on its own does not count, because a new file beside it would
    then go unchecked."""
    folders = [Path(entry) for entry in named]
    return sorted(
        name
        for name in files
        if name.endswith(".py")
        and not any(folder in Path(name).parents for folder in folders)
    )


def test_a_py_file_named_on_its_own_is_found() -> None:
    files = ["tests/test_a.py", "tests/deep/test_b.py", "lib/c.py", "bin/tool"]
    assert outside_named_folders(files, ["bin/tool", "tests", "lib/c.py"]) == [
        "lib/c.py"
    ]


def test_mypy_names_the_folders_that_hold_python() -> None:
    named = settings()["tool"]["mypy"]["files"]
    missing = outside_named_folders(tracked(), named)
    assert missing == [], "name the folders holding these in [tool.mypy] files"
