"""The `standards` and `compliance` jobs of self-test.yml give trew each
job's result.

Both jobs pass GitHub's `needs` to trew's compliance.yml, whose `trew
results from-jobs` gives each rule and suite case that a `[[job]]` of
standards.toml judges that job's result. The case `gates/<job>` of the
suite `gates` is the job's own result, and the python-standards rules that
the `python` job's steps check take that job's result too. The `file-size`
job gives REPO-12 of repo-standards its result, so on a pull request a
failed, cancelled or skipped `file-size` job fails `standards / compliance`.
"""

import tomllib
from pathlib import Path
from typing import Any

import yaml

ROOT = Path(__file__).resolve().parent.parent
WORKFLOW = ROOT / ".github" / "workflows" / "self-test.yml"
STANDARDS = ROOT / "standards.toml"
INDEXES = ROOT / "standards"

# The jobs that test this repository, which are the cases of the suite
# `gates`, in the order of standards.toml's `[[job]]` entries.
GATES = ["application", "library", "rule-groups", "pins", "python"]
# The python-standards rules that the `python` job's lock, lint, format,
# types and tests steps check. trew judges PY-1, a version pin, itself.
PYTHON_RULES = [f"python-standards/PY-{n}" for n in range(2, 7)]
# The job that checks REPO-12 on pull requests and in each run on main. It
# is not a case of the suite `gates`, and its entry comes after theirs.
FILE_SIZE = "file-size"


def standards() -> dict[str, Any]:
    return tomllib.loads(STANDARDS.read_text())


def judges() -> dict[str, list[str]]:
    return {job["name"]: job["judges"] for job in standards().get("job", [])}


def workflow_jobs() -> dict[str, Any]:
    return yaml.safe_load(WORKFLOW.read_text())["jobs"]


def test_each_job_judges_its_case_and_the_python_job_its_rules() -> None:
    assert standards()["schema"] == "trew/standards/v3"
    assert judges() == {
        "application": ["gates/application"],
        "library": ["gates/library"],
        "rule-groups": ["gates/rule-groups"],
        "pins": ["gates/pins"],
        "python": [*PYTHON_RULES, "gates/python"],
        FILE_SIZE: ["repo-standards/REPO-12"],
    }
    assert list(judges()) == [*GATES, FILE_SIZE]
    suites = {suite["name"]: suite["cases"] for suite in standards()["suite"]}
    assert suites["gates"] == GATES


def test_every_rule_of_the_tests_group_is_judged_by_a_job() -> None:
    """Each rule that an index in standards/ puts in the group `testing`,
    whose title is Tests, gets a job's result, so the page's Tests cell
    reads current when the jobs ran."""
    judged = {rule for ids in judges().values() for rule in ids}
    for index in sorted(INDEXES.glob("*.toml")):
        table = tomllib.loads(index.read_text())
        for rule, group in table["rules"].items():
            if group == "testing":
                assert f"{table['standard']}/{rule}" in judged


def test_compliance_passes_the_jobs_results_from_every_run_on_main() -> None:
    compliance = workflow_jobs()["compliance"]
    assert compliance["needs"] == [*GATES, FILE_SIZE]
    condition = " ".join(compliance["if"].split())
    assert condition == (
        "!cancelled()"
        " && github.event_name != 'pull_request'"
        " && github.event_name != 'merge_group'"
        " && github.ref == 'refs/heads/main'"
    )
    # GitHub's expression, which the test names as plain text.
    assert compliance["with"] == {"needs": "$" + "{{ toJSON(needs) }}"}


def test_standards_gates_each_pull_request_on_the_same_jobs_results() -> None:
    """The ruleset requires `standards / compliance`, so the `standards`
    job waits for the jobs that `compliance` waits for, runs whatever their
    results unless the run is cancelled, and passes them to trew's gate."""
    jobs = workflow_jobs()
    standards = jobs["standards"]
    assert standards["needs"] == [*GATES, FILE_SIZE]
    condition = " ".join(standards["if"].split())
    assert condition == "!cancelled() && github.event_name == 'pull_request'"
    assert standards["uses"] == jobs["compliance"]["uses"]
    # GitHub's expression, which the test names as plain text.
    assert standards["with"] == {"needs": "$" + "{{ toJSON(needs) }}", "gate": True}


def test_no_job_or_script_of_its_own_writes_a_results_file() -> None:
    assert "results" not in workflow_jobs()
    assert "compliance-results" not in WORKFLOW.read_text()
    assert not (ROOT / "scripts" / "compliance-results.sh").exists()
    assert not (ROOT / "tests" / "compliance-results.sh").exists()
