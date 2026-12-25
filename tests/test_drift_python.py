"""bin/drift runs on the Python that the lane's runner ships.

rust-lane.yml runs bin/drift with the system python3 of ubuntu-24.04, which
is Python 3.12, while this repository's own checks run on the release
.python-version names. ruff formats bin/drift for Python 3.12
([tool.ruff.per-file-target-version]); this test fails when the script
uses grammar that Python 3.12 refuses.
"""

import ast
from pathlib import Path

DRIFT = Path(__file__).resolve().parent.parent / "bin" / "drift"


def test_grammar_newer_than_python_3_12_is_found() -> None:
    source = "try:\n    pass\nexcept OSError, ValueError:\n    pass\n"
    try:
        ast.parse(source, feature_version=(3, 12))
    except SyntaxError:
        return
    raise AssertionError("Python 3.12's grammar accepted an unparenthesised except")


def test_bin_drift_parses_as_python_3_12() -> None:
    ast.parse(DRIFT.read_text(encoding="utf-8"), feature_version=(3, 12))
