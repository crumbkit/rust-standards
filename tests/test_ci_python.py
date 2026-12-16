"""Every CI job that runs the repository's Python runs it on the release
.python-version names (python-standards PY-1).

A job without actions/setup-python runs on the runner's own python3, which
is a different release, so a check that passes there says nothing about the
pinned one.
"""

from pathlib import Path
from typing import Any

import yaml

ROOT = Path(__file__).resolve().parent.parent
WORKFLOW = ROOT / ".github" / "workflows" / "self-test.yml"

# A run step that contains one of these runs the repository's Python. The
# results job passes the python job's result as the word `python=<result>`,
# which runs no Python, so a bare "python" is not a marker.
RUNS_PYTHON = ("python3", "python ", "python -", "bin/pins", "tests/pins.sh", "uv ")


def jobs(workflow: Path) -> dict[str, Any]:
    return yaml.safe_load(workflow.read_text())["jobs"]


def runs_python(job: dict[str, Any]) -> bool:
    return any(
        marker in step.get("run", "")
        for step in job.get("steps", [])
        for marker in RUNS_PYTHON
    )


def sets_up_pinned_python_first(job: dict[str, Any]) -> bool:
    """Says whether the job installs the .python-version release before
    its first run step."""
    for step in job.get("steps", []):
        if "run" in step:
            return False
        if step.get("uses", "").startswith("actions/setup-python@"):
            return step.get("with", {}).get("python-version-file") == ".python-version"
    return False


def unpinned(workflow: Path) -> list[str]:
    return sorted(
        name
        for name, job in jobs(workflow).items()
        if runs_python(job) and not sets_up_pinned_python_first(job)
    )


def test_a_job_on_the_runners_python_is_found(tmp_path: Path) -> None:
    workflow = tmp_path / "ci.yml"
    workflow.write_text(
        """
jobs:
  runner:
    steps:
      - uses: actions/checkout@v7
      - run: sh tests/pins.sh
  late:
    steps:
      - run: sh tests/pins.sh
      - uses: actions/setup-python@v7
        with:
          python-version-file: .python-version
  pinned:
    steps:
      - uses: actions/setup-python@v7
        with:
          python-version-file: .python-version
      - run: uv run --frozen pytest
  shell:
    steps:
      - run: sh .standards/bin/rule-groups .
  results:
    steps:
      - run: sh scripts/compliance-results.sh "pins=$PINS" "python=$PYTHON"
  interpreter:
    steps:
      - run: python3 -c 'print(1)'
"""
    )
    assert unpinned(workflow) == ["interpreter", "late", "runner"]


def test_every_job_that_runs_python_installs_the_pinned_release() -> None:
    assert unpinned(WORKFLOW) == [], (
        "add actions/setup-python with python-version-file: .python-version"
    )
