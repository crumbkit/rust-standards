"""The fixture crate in tests/fixture holds every baseline entry it tests.

The self-test runs the shared lane on tests/fixture, and each case in
tests/fixture/src/lints.rs carries an `#[expect]` that fails the lane when
its lint stops firing. That proves a lint only when the fixture's
clippy.toml and lint tables hold the baseline's entries. Clippy reads one
clippy.toml, so the fixture's file joins the entries of the base, service
and library files, and these tests fail when the baseline gains an entry
that the fixture lacks.
"""

import tomllib
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
FIXTURE = ROOT / "tests" / "fixture"
CLIPPY_FILES = ["base.toml", "cli.toml", "service.toml", "library.toml"]
LINT_FILES = ["base.toml", "cli.toml", "library.toml"]


def load(path: Path) -> dict:
    with path.open("rb") as file:
        return tomllib.load(file)


def missing_clippy_entries(baseline: dict, fixture: dict) -> list[str]:
    """Returns each setting and list entry of `baseline` that `fixture`
    lacks or sets to another value."""
    missing: list[str] = []
    for key, value in baseline.items():
        if isinstance(value, list):
            have = fixture.get(key, [])
            missing.extend(f"{key}: {entry}" for entry in value if entry not in have)
        elif fixture.get(key) != value:
            missing.append(f"{key} = {value}")
    return missing


def missing_lints(baseline: dict, fixture: dict) -> list[str]:
    """Returns each lint of the baseline's [workspace.lints] tables that the
    fixture's tables lack or set to another level."""
    missing: list[str] = []
    for tool, lints in baseline["workspace"]["lints"].items():
        have = fixture.get("workspace", {}).get("lints", {}).get(tool, {})
        for lint, level in lints.items():
            if have.get(lint) != level:
                missing.append(f"{tool}::{lint} = {level}")
    return missing


def test_a_missing_or_changed_clippy_entry_is_found() -> None:
    baseline = {
        "too-many-lines-threshold": 150,
        "disallowed-methods": [{"path": "a::b", "reason": "r"}],
    }
    fixture = {"too-many-lines-threshold": 100, "disallowed-methods": []}
    assert missing_clippy_entries(baseline, fixture) == [
        "too-many-lines-threshold = 150",
        "disallowed-methods: {'path': 'a::b', 'reason': 'r'}",
    ]


def test_a_missing_lint_is_found() -> None:
    baseline = {"workspace": {"lints": {"clippy": {"panic": "deny"}}}}
    assert missing_lints(baseline, {}) == ["clippy::panic = deny"]


def test_the_fixture_clippy_toml_holds_every_base_service_and_library_entry() -> None:
    fixture = load(FIXTURE / "clippy.toml")
    missing: list[str] = []
    for name in CLIPPY_FILES:
        baseline = load(ROOT / "baseline" / "clippy" / name)
        missing.extend(
            f"{name}: {entry}" for entry in missing_clippy_entries(baseline, fixture)
        )
    assert missing == [], "copy these entries into tests/fixture/clippy.toml"


def test_the_fixture_lint_tables_copy_the_base_and_library_lints() -> None:
    fixture = load(FIXTURE / "Cargo.toml")
    missing: list[str] = []
    for name in LINT_FILES:
        baseline = load(ROOT / "baseline" / "lints" / name)
        missing.extend(f"{name}: {lint}" for lint in missing_lints(baseline, fixture))
    assert missing == [], "copy these lints into tests/fixture/Cargo.toml"
