"""The `debug profile` step of rust-lane.yml (BASE-59), run on small checkouts.

Each test writes a checkout into a temporary folder, runs the step's own
script from the workflow there, as the lane does, and reads its exit code
and the keys it names.
"""

import os
import subprocess
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parent.parent
PROFILE = """
[profile.dev]
debug = "line-tables-only"

[profile.dev.package."*"]
debug = false
"""
MANIFEST = '[package]\nname = "case"\nversion = "0.0.0"\n'


def step_script() -> str:
    workflow = yaml.safe_load((ROOT / ".github/workflows/rust-lane.yml").read_text())
    steps = workflow["jobs"]["lane"]["steps"]
    return next(step["run"] for step in steps if step.get("name") == "debug profile")


def run_step(workspace: Path, checkout: Path) -> subprocess.CompletedProcess[str]:
    env = dict(os.environ, CHECKOUT_ROOT=str(checkout))
    return subprocess.run(
        ["bash", "-e", "-c", step_script()],
        cwd=workspace,
        env=env,
        capture_output=True,
        text=True,
        check=False,
    )


def write(path: Path, text: str) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)


def test_a_manifest_with_the_profile_passes(tmp_path: Path) -> None:
    write(tmp_path / "Cargo.toml", MANIFEST + PROFILE)
    result = run_step(tmp_path, tmp_path)
    assert result.returncode == 0, result.stdout


def test_a_manifest_without_the_profile_names_both_keys(tmp_path: Path) -> None:
    write(tmp_path / "Cargo.toml", MANIFEST)
    result = run_step(tmp_path, tmp_path)
    assert result.returncode == 1
    assert "profile.dev.debug is not set" in result.stdout
    assert 'profile.dev.package."*".debug is not set' in result.stdout


def test_a_test_profile_that_turns_debug_back_on_fails(tmp_path: Path) -> None:
    write(
        tmp_path / "Cargo.toml", MANIFEST + PROFILE + '[profile.test]\ndebug = "full"\n'
    )
    result = run_step(tmp_path, tmp_path)
    assert result.returncode == 1
    assert 'Cargo.toml: profile.test.debug is "full"' in result.stdout


def test_a_config_beside_the_manifest_that_turns_debug_back_on_fails(
    tmp_path: Path,
) -> None:
    write(tmp_path / "Cargo.toml", MANIFEST + PROFILE)
    write(tmp_path / ".cargo/config.toml", "[profile.dev]\ndebug = true\n")
    result = run_step(tmp_path, tmp_path)
    assert result.returncode == 1
    assert "profile.dev.debug is true" in result.stdout


def test_a_config_at_the_checkout_root_above_the_workspace_fails(
    tmp_path: Path,
) -> None:
    workspace = tmp_path / "crates/app"
    write(workspace / "Cargo.toml", MANIFEST + PROFILE)
    write(tmp_path / ".cargo/config.toml", "[profile.dev]\ndebug = true\n")
    result = run_step(workspace, tmp_path)
    assert result.returncode == 1
    assert "BASE-59: .cargo/config.toml: profile.dev.debug is true" in result.stdout


def test_a_config_under_the_old_name_fails(tmp_path: Path) -> None:
    workspace = tmp_path / "crates/app"
    write(workspace / "Cargo.toml", MANIFEST + PROFILE)
    write(tmp_path / "crates/.cargo/config", '[profile.dev.package."*"]\ndebug = 2\n')
    result = run_step(workspace, tmp_path)
    assert result.returncode == 1
    assert 'crates/.cargo/config: profile.dev.package."*".debug is 2' in result.stdout


def test_a_config_above_the_checkout_is_not_read(tmp_path: Path) -> None:
    checkout = tmp_path / "checkout"
    write(checkout / "Cargo.toml", MANIFEST + PROFILE)
    write(tmp_path / ".cargo/config.toml", "[profile.dev]\ndebug = true\n")
    result = run_step(checkout, checkout)
    assert result.returncode == 0, result.stdout


def test_none_and_0_mean_no_debug_information_for_dependencies(
    tmp_path: Path,
) -> None:
    for value in ['"none"', "0"]:
        write(
            tmp_path / "Cargo.toml",
            MANIFEST + PROFILE.replace("debug = false", f"debug = {value}"),
        )
        result = run_step(tmp_path, tmp_path)
        assert result.returncode == 0, (value, result.stdout)
