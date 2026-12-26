"""The `file-size` job of self-test.yml checks REPO-12 of repo-standards.

crumbkit/standards' file-size.yml downloads bin/file-size from the commit
that standards/repo-standards.toml names, so the job pins file-size.yml at
that same commit, and the index lists REPO-12.
"""

import tomllib
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parent.parent
WORKFLOW = ROOT / ".github" / "workflows" / "self-test.yml"
INDEX = ROOT / "standards" / "repo-standards.toml"


def test_the_file_size_job_runs_on_each_pull_request_at_the_index_commit() -> None:
    index = tomllib.loads(INDEX.read_text())
    assert "REPO-12" in index["rules"], "the index lists REPO-12"
    job = yaml.safe_load(WORKFLOW.read_text())["jobs"]["file-size"]
    assert job["if"] == "github.event_name == 'pull_request'"
    assert job["permissions"] == {"contents": "read"}
    assert job["uses"] == (
        f"crumbkit/standards/.github/workflows/file-size.yml@{index['commit']}"
    )
