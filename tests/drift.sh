#!/bin/sh
# check calls each test function by name, which shellcheck cannot follow.
# shellcheck disable=SC2329
# Tests bin/drift. Each test copies tests/drift/good, a project that passes
# every step, into a new git repository, changes one file, runs the script
# on it, and prints "ok" or "FAIL" with its name. The script exits 1 when
# any test fails.
set -u
cd "$(dirname "$0")/.." || exit 2
script=$(pwd)/bin/drift
good=$(pwd)/tests/drift/good
out=$(mktemp)
err=$(mktemp)
project=$(mktemp -d)
trap 'rm -rf "$out" "$err" "$project"' EXIT
failed=0
status=0

# fresh makes the project a new git repository holding a copy of the good
# project, with every file added to the index.
fresh() {
  rm -rf "$project"
  mkdir -p "$project"
  cp -R "$good/." "$project"
  git -C "$project" init -q
  git -C "$project" add -A
}

# write <path> writes standard input to <path> in the project and adds it.
write() {
  mkdir -p "$(dirname "$project/$1")"
  cat >"$project/$1"
  git -C "$project" add -- "$1"
}

# run [<argument>...] runs the script on the project and keeps its exit
# status in $status, its stdout in $out and its stderr in $err.
run() {
  python3 -I "$script" "$@" "$project" >"$out" 2>"$err"
  status=$?
}

exits() { [ "$status" -eq "$1" ]; }
prints() { grep -qF -- "$1" "$out"; }
never_prints() { ! grep -qF -- "$1" "$out"; }
says() { grep -qF -- "$1" "$err"; }
no_traceback() { ! grep -q Traceback "$err"; }

check() {
  if "$2"; then
    echo "ok   $1"
  else
    echo "FAIL $1"
    echo "  exit $status; stdout:"
    sed 's/^/    /' "$out"
    echo "  stderr:"
    sed 's/^/    /' "$err"
    failed=1
  fi
}

good_project_passes() {
  fresh
  run
  exits 0 && [ "$(grep -c '^ok ' "$out")" -eq 10 ] && never_prints FAIL
}
check "a project that follows every drift rule passes all ten steps" good_project_passes

inline_test_module_fails() {
  fresh
  write src/lib.rs <<'EOF'
//! A library.

#[cfg(test)]
mod tests {
    #[test]
    fn works() {}
}
EOF
  run
  exits 1 && prints "FAIL test-layout BASE-22" && prints "src/lib.rs:3:"
}
check "an inline mod tests block under #[cfg(test)] fails test-layout" inline_test_module_fails

test_only_function_fails() {
  fresh
  write src/lib.rs <<'EOF'
#[cfg(test)]
fn helper() {}
EOF
  run
  exits 1 && prints "src/lib.rs:1:" && prints "FAIL test-layout"
}
check "a #[cfg(test)] function under src fails test-layout" test_only_function_fails

module_declarations_pass() {
  fresh
  write src/lib.rs <<'EOF'
#[cfg(test)] mod tests;

#[cfg(test)]
// The helpers of the tests.
#[path = "helpers.rs"]
pub(crate) mod helpers;
EOF
  run
  exits 0 && prints "ok   test-layout"
}
check "#[cfg(test)] on a module declaration passes test-layout, with attributes and comments between" module_declarations_pass

dependency_without_reason_fails() {
  fresh
  write Cargo.toml <<'EOF'
[package]
name = "drift-good"
edition = "2024"

[dependencies]
# Logs each request.
tracing = "0.1"
serde = "1"
remote = { git = "https://example.invalid/owner/repo" }
shared.workspace = true
local = { path = "local" }

[target.'cfg(unix)'.dev-dependencies.nix]
version = "0.30"

[profile.release]
overflow-checks = true
EOF
  run
  exits 1 && prints "FAIL dependency-reasons BASE-23" && prints "Cargo.toml:8:" \
    && prints "Cargo.toml:9:" && prints "Cargo.toml:13:" \
    && never_prints "Cargo.toml:7:" && never_prints "Cargo.toml:10:" \
    && never_prints "Cargo.toml:11:"
}
check "a dependency with a version or git source and no comment above it fails dependency-reasons" dependency_without_reason_fails

nested_manifest_is_read() {
  fresh
  write crates/inner/Cargo.toml <<'EOF'
[package]
name = "inner"
edition = "2024"

[build-dependencies]
cc = "1"
EOF
  run
  exits 1 && prints "crates/inner/Cargo.toml:6:"
}
check "dependency-reasons reads every Cargo.toml in the project" nested_manifest_is_read

proptest_without_seed_fails() {
  fresh
  cat >>"$project/Cargo.lock" <<'EOF'

[[package]]
name = "proptest"
version = "1.9.0"
EOF
  write .cargo/config.toml <<'EOF'
[env]
PROPTEST_DISABLE_FAILURE_PERSISTENCE = "1"
EOF
  run
  exits 1 && prints "FAIL proptest-seed BASE-54" && prints "PROPTEST_RNG_SEED" \
    && never_prints "PROPTEST_DISABLE_FAILURE_PERSISTENCE"
}
check "a lock file with proptest and no PROPTEST_RNG_SEED fails proptest-seed" proptest_without_seed_fails

proptest_with_settings_passes() {
  fresh
  cat >>"$project/Cargo.lock" <<'EOF'

[[package]]
name = "proptest"
version = "1.9.0"
EOF
  write .cargo/config.toml <<'EOF'
[env]
PROPTEST_RNG_SEED = "1"
PROPTEST_DISABLE_FAILURE_PERSISTENCE = { value = "1", force = true }
EOF
  run
  exits 0 && prints "ok   proptest-seed"
}
check "a lock file with proptest and both settings passes proptest-seed" proptest_with_settings_passes

no_proptest_needs_no_seed() {
  fresh
  write .cargo/config.toml <<'EOF'
[env]
EOF
  run
  exits 0 && prints "ok   proptest-seed"
}
check "a lock file without proptest needs no seed" no_proptest_needs_no_seed

default_feature_fails() {
  fresh
  write Cargo.toml <<'EOF'
[package]
name = "drift-good"
edition = "2024"

[features]
default = ["double"]
# Adds doubling.
double = []
triple = []

[profile.release]
overflow-checks = true
EOF
  run
  exits 1 && prints "FAIL feature-table LIB-6" && prints "Cargo.toml:6:" \
    && prints "Cargo.toml:9:" && never_prints "Cargo.toml:8:"
}
check "a default feature or a feature without a comment above it fails feature-table" default_feature_fails

empty_default_passes() {
  fresh
  write Cargo.toml <<'EOF'
[package]
name = "drift-good"
edition = "2024"

[features]
default = []

[profile.release]
overflow-checks = true
EOF
  run
  exits 0 && prints "ok   feature-table"
}
check "an empty default feature list passes feature-table" empty_default_passes

features_only_for_libraries() {
  fresh
  sed 's/"library", //' "$good/rust-standards.toml" | write rust-standards.toml
  write Cargo.toml <<'EOF'
[package]
name = "drift-good"
edition = "2024"

[features]
default = ["double"]
double = []

[profile.release]
overflow-checks = true
EOF
  run
  exits 0 && never_prints feature-table
}
check "a project without the library profile skips feature-table" features_only_for_libraries

elapsed_bound_in_tests_fails() {
  fresh
  write src/tests.rs <<'EOF'
#[test]
fn is_quick() {
    let start = std::time::Instant::now();
    assert!(start.elapsed() < std::time::Duration::from_millis(50));
}
EOF
  write tests/timing.rs <<'EOF'
#[test]
fn is_quick() {
    let limit = std::time::Duration::from_secs(1);
    let start = std::time::Instant::now();
    assert!(limit > start.elapsed());
    assert!(start.elapsed().as_millis() <= 50);
    match start.elapsed() { _ => {} }
    let _ = |x: u8| -> std::time::Duration { start.elapsed() };
}
EOF
  run
  exits 1 && prints "FAIL elapsed-bound BASE-35" && prints "src/tests.rs:4:" \
    && prints "tests/timing.rs:5:" && prints "tests/timing.rs:6:" \
    && never_prints "tests/timing.rs:7:" && never_prints "tests/timing.rs:8:" \
    && never_prints "src/lib.rs"
}
check "an upper bound on .elapsed() in a test file fails elapsed-bound, and the same line outside tests passes" elapsed_bound_in_tests_fails

instrument_without_skip_all_fails() {
  fresh
  write src/lib.rs <<'EOF'
#[instrument]
pub fn a() {}

#[tracing::instrument(
    skip_all,
    fields(id = 1)
)]
pub fn b() {}

#[tracing::instrument(fields(id = 1))]
pub fn c() {}
EOF
  run
  exits 1 && prints "FAIL instrument SVC-9" && prints "src/lib.rs:1:" \
    && prints "src/lib.rs:10:" && never_prints "src/lib.rs:4:"
}
check "an #[instrument] attribute without skip_all fails instrument" instrument_without_skip_all_fails

instrument_only_for_services() {
  fresh
  sed 's/, "service"//' "$good/rust-standards.toml" | write rust-standards.toml
  write src/lib.rs <<'EOF'
#[instrument]
pub fn a() {}
EOF
  run
  exits 0 && never_prints instrument
}
check "a project without the service profile skips instrument" instrument_only_for_services

missing_lanes_decision_fails() {
  fresh
  write rust-standards.toml <<'EOF'
schema = "rust-standards/adoption/v1"
profiles = ["base"]

[[decision]]
id = "unsafe"
requirement = "None."
purpose = "None."
realizations = ["src/lib.rs"]
EOF
  run
  exits 1 && prints "FAIL lanes-decision BASE-25" && prints "rust-standards.toml:"
}
check "a map without a lanes decision fails lanes-decision" missing_lanes_decision_fails

empty_lanes_field_fails() {
  fresh
  sed 's/^purpose = .*/purpose = ""/' "$good/rust-standards.toml" | write rust-standards.toml
  run
  exits 1 && prints "FAIL lanes-decision" && prints "purpose"
}
check "a lanes decision with an empty field fails lanes-decision" empty_lanes_field_fails

untracked_lock_fails() {
  fresh
  git -C "$project" rm -q --cached Cargo.lock
  run
  exits 1 && prints "FAIL lockfile-edition BASE-26" && prints "Cargo.lock"
}
check "a Cargo.lock that git does not track fails lockfile-edition" untracked_lock_fails

old_edition_fails() {
  fresh
  write crates/inner/Cargo.toml <<'EOF'
[package]
name = "inner"
edition = "2021"
EOF
  write crates/shared/Cargo.toml <<'EOF'
[package]
name = "shared"
edition.workspace = true
EOF
  write Cargo.toml <<'EOF'
[package]
name = "drift-good"
edition = "2024"

[workspace.package]
edition = "2024"

[profile.release]
overflow-checks = true
EOF
  run
  exits 1 && prints "crates/inner/Cargo.toml" && prints "2021" \
    && never_prints "crates/shared"
}
check "a package on an edition before 2024 fails lockfile-edition, and one that inherits 2024 passes" old_edition_fails

release_profile_fails() {
  fresh
  write Cargo.toml <<'EOF'
[package]
name = "drift-good"
edition = "2024"

[profile.release]
panic = "abort"
EOF
  run
  exits 1 && prints "FAIL release-profile BASE-27" && prints "overflow-checks" \
    && prints "panic"
}
check "a release profile without overflow-checks or with panic = abort fails release-profile" release_profile_fails

toolchain_channel_fails() {
  fresh
  printf '[toolchain]\nchannel = "stable"\n' | write rust-toolchain.toml
  run
  exits 1 && prints "FAIL toolchain BASE-58" && prints "stable"
}
check "a toolchain channel that names no exact release fails toolchain" toolchain_channel_fails

exception_skips_paths() {
  fresh
  write src/extra/lib.rs <<'EOF'
#[cfg(test)]
mod tests {}
EOF
  cat >>"$project/rust-standards.toml" <<'EOF'

[[exception]]
rule = "BASE-22"
paths = ["src/extra/"]
owner = "the owner"
reason = "a made-up reason"
correction = "a made-up correction"
EOF
  run
  exits 0 && prints "ok   test-layout"
}
check "an exception in the map skips the paths it lists for its rule" exception_skips_paths

missing_map_is_refused() {
  fresh
  rm "$project/rust-standards.toml"
  run
  exits 2 && says "rust-standards.toml" && no_traceback
}
check "a project without a map is refused with exit 2" missing_map_is_refused

broken_map_is_refused() {
  fresh
  printf 'profiles = [\n' | write rust-standards.toml
  run
  exits 2 && says "rust-standards.toml" && no_traceback
}
check "a map that is not TOML is refused with exit 2" broken_map_is_refused

map_option_names_the_map() {
  fresh
  mv "$project/rust-standards.toml" "$project/map.toml"
  run --map "$project/map.toml"
  exits 0
}
check "--map names a map file with a name other than rust-standards.toml" map_option_names_the_map

exit "$failed"
