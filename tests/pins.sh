#!/bin/sh
# check calls each test function by name, which shellcheck cannot follow.
# shellcheck disable=SC2329
# Tests bin/pins against the fixtures in tests/pins/ and checks the
# repository's own profiles/pins.toml. Each test prints "ok" or "FAIL" with
# its name, and the script exits 1 when any test fails.
set -u
cd "$(dirname "$0")/.." || exit 2
script=bin/pins
fixtures=tests/pins
out=$(mktemp)
err=$(mktemp)
trap 'rm -f "$out" "$err"' EXIT
failed=0
status=0

# run <standard-dir> runs the script and keeps its exit status in $status,
# its stdout in $out and its stderr in $err.
run() {
  python3 -I "$script" "$@" >"$out" 2>"$err"
  status=$?
}

exits() { [ "$status" -eq "$1" ]; }
says() { grep -q -- "$1" "$err"; }
prints() { [ "$(cat "$out")" = "$1" ]; }

# check <name> <test function> runs the function and reports the test.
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

own_pins_hold() {
  run .
  exits 0 && [ -s "$out" ] && [ ! -s "$err" ]
}
check "this repository's pins.toml holds" own_pins_hold

every_place_and_shape_holds() {
  run "$fixtures/good"
  exits 0 && prints "BASE-1 toolchain.toml
BASE-1 .version
BASE-1 ui/.tool
BASE-1 Manifest"
}
check "a pin of each place and each release shape prints its rule and file" \
  every_place_and_shape_holds

not_toml_fails() {
  run "$fixtures/not-toml"
  exits 1 && says "does not parse"
}
check "a pins.toml that does not parse exits 1" not_toml_fails

unknown_rule_fails() {
  run "$fixtures/unknown-rule"
  exits 1 && says "BASE-9" && says "no profile"
}
check "a pin whose rule no profile table lists exits 1 naming it" \
  unknown_rule_fails

no_place_fails() {
  run "$fixtures/no-place"
  exits 1 && says "pin 1" && says "exactly one of key, line and prefix"
}
check "a pin that names no place exits 1" no_place_fails

two_places_fail() {
  run "$fixtures/two-places"
  exits 1 && says "exactly one of key, line and prefix"
}
check "a pin that names two places exits 1" two_places_fail

bad_shape_fails() {
  run "$fixtures/bad-shape"
  exits 1 && says "x.y.z.w"
}
check "a pin whose release is not a known shape exits 1 naming it" \
  bad_shape_fails

bad_line_fails() {
  run "$fixtures/bad-line"
  exits 1 && says '"last"'
}
check "a pin whose line is not first exits 1" bad_line_fails

unknown_key_fails() {
  run "$fixtures/unknown-key"
  exits 1 && says "newest"
}
check "a pin with a key the format lacks exits 1 naming it" unknown_key_fails

outside_file_fails() {
  run "$fixtures/outside-file"
  exits 1 && says "../.version"
}
check "a pin whose file leaves the map's folder exits 1" outside_file_fails

no_pins_fails() {
  run "$fixtures/no-pins"
  exits 1 && says "no \[\[pin\]\]"
}
check "a pins.toml with no pin exits 1" no_pins_fails

no_file_cannot_read() {
  run "$fixtures/no-file"
  exits 2 && says "cannot read"
}
check "a standard with no pins.toml exits 2" no_file_cannot_read

exit "$failed"
