#!/bin/sh
# check calls each test function by name, which shellcheck cannot follow.
# shellcheck disable=SC2329
# Tests bin/pins against the fixtures in tests/pins/ and checks the
# repository's own profiles/pins.toml against tests/pins.expected. Each test
# prints "ok" or "FAIL" with its name, and the script exits 1 when any test
# fails.
set -u
cd "$(dirname "$0")/.." || exit 2
script=bin/pins
fixtures=tests/pins
projects=$fixtures/projects
out=$(mktemp)
err=$(mktemp)
made=$(mktemp -d)
trap 'rm -rf "$out" "$err" "$made"' EXIT
failed=0
status=0

# run [--project <dir>] <standard-dir> runs the script and keeps its exit
# status in $status, its stdout in $out and its stderr in $err.
run() {
  python3 -I "$script" "$@" >"$out" 2>"$err"
  status=$?
}

exits() { [ "$status" -eq "$1" ]; }
says() { grep -q -- "$1" "$err"; }
prints() { [ "$(cat "$out")" = "$1" ]; }
no_traceback() { ! grep -q Traceback "$err"; }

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
  exits 0 && prints "$(cat tests/pins.expected)" && [ ! -s "$err" ]
}
check "this repository's pins.toml holds and names the pins tests/pins.expected lists" \
  own_pins_hold

every_place_and_shape_holds() {
  run "$fixtures/good"
  exits 0 && prints "BASE-1 toolchain.toml
BASE-1 .version
BASE-1 ui/.tool
BASE-1 Manifest
BASE-1 Package.swift"
}
check "a pin of each place and each release shape prints its rule and file" \
  every_place_and_shape_holds

not_toml_fails() {
  run "$fixtures/not-toml"
  exits 1 && says "does not parse"
}
check "a pins.toml that does not parse exits 1" not_toml_fails

# Git and the push boundary read every committed file as UTF-8 text, so the
# two fixtures whose bytes are not UTF-8 are made here.
mkdir -p "$made/not-utf8/profiles" "$made/unreadable-profile/profiles"
cp "$fixtures/good/profiles/base.md" "$made/not-utf8/profiles/"
printf '[[pin]]\nrule = "BASE-1\377"\n' >"$made/not-utf8/profiles/pins.toml"
cp "$fixtures/good/profiles/base.md" "$fixtures/good/profiles/pins.toml" \
  "$made/unreadable-profile/profiles/"
printf '| ID | Group |\n| --- | --- |\n| BASE-3 | \377 |\n' \
  >"$made/unreadable-profile/profiles/broken.md"

not_utf8_cannot_read() {
  run "$made/not-utf8"
  exits 2 && says "UTF-8" && no_traceback
}
check "a pins.toml that is not UTF-8 exits 2 with a message" not_utf8_cannot_read

unknown_rule_fails() {
  run "$fixtures/unknown-rule"
  exits 1 && says "BASE-9" && says "no profile"
}
check "a pin whose rule no profile table lists exits 1 naming it" \
  unknown_rule_fails

other_group_fails() {
  run "$fixtures/other-group"
  exits 1 && says "BASE-2" && says "language-version"
}
check "a pin whose rule is outside the language-version group exits 1" \
  other_group_fails

missing_strings_fail() {
  run "$fixtures/missing-strings"
  exits 1 && says "pin 1 lacks rule" && says "pin 2 lacks file" &&
    says "pin 3 lacks release"
}
check "a pin that lacks rule, file or release exits 1 naming each" \
  missing_strings_fail

no_place_fails() {
  run "$fixtures/no-place"
  exits 1 && says "pin 1" && says "names no place"
}
check "a pin that names no place exits 1" no_place_fails

key_with_line_fails() {
  run "$fixtures/two-places"
  exits 1 && says "key takes neither line nor prefix"
}
check "a pin that names a key and a line exits 1" key_with_line_fails

bad_key_path_fails() {
  run "$fixtures/bad-key-path"
  exits 1 && says "toolchain..channel"
}
check "a pin whose key path is not dotted bare keys exits 1" bad_key_path_fails

empty_prefix_fails() {
  run "$fixtures/empty-prefix"
  exits 1 && says "prefix"
}
check "a pin with an empty prefix exits 1" empty_prefix_fails

blank_prefix_fails() {
  run "$fixtures/blank-prefix"
  exits 1 && says "prefix"
}
check "a pin whose prefix is only whitespace exits 1" blank_prefix_fails

bad_shape_fails() {
  run "$fixtures/bad-shape"
  exits 1 && says "x.y.z.w"
}
check "a pin whose release is not a known shape exits 1 naming it" \
  bad_shape_fails

literal_not_letters_fails() {
  run "$fixtures/literal-not-letters"
  exits 1 && says '\[.z\]x.y'
}
check "a release whose optional literal is not letters exits 1" \
  literal_not_letters_fails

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

absolute_file_fails() {
  run "$fixtures/absolute-file"
  exits 1 && says "/etc/.version"
}
check "a pin whose file is absolute exits 1" absolute_file_fails

unplain_files_fail() {
  run "$fixtures/unplain-files"
  exits 1 && says 'pin 1 names the file a\\b' && says "pin 2 names the file C:x" &&
    says "pin 3 names the file ./a" && says "pin 4 names the file a//b" &&
    says "pin 5 names the file a/,"
}
check "a backslash, drive, ./, // or trailing-slash file exits 1" unplain_files_fail

duplicate_fails() {
  run "$fixtures/duplicate"
  exits 1 && says "pin 2" && says "pin 1"
}
check "two pins of one rule and file exit 1" duplicate_fails

top_level_key_fails() {
  run "$fixtures/top-level-key"
  exits 1 && says "schema"
}
check "a top-level key other than pin exits 1 naming it" top_level_key_fails

not_a_table_fails() {
  run "$fixtures/not-a-table"
  exits 1 && says "pin 1 is not a table"
}
check "a pin entry that is not a table exits 1" not_a_table_fails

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

no_profiles_cannot_read() {
  run "$fixtures/no-profiles"
  exits 2 && says "profiles/\*.md" && [ ! -s "$out" ]
}
check "a standard with no profiles/*.md exits 2" no_profiles_cannot_read

unreadable_profile_cannot_read() {
  run "$made/unreadable-profile"
  exits 2 && says "broken.md" && no_traceback
}
check "a profile that cannot be read exits 2 with a message" \
  unreadable_profile_cannot_read

# Judging pins against a project's files.

# Each case in tests/own-pins/ holds a project/ folder and an expected file:
# the output of judging this repository's own pins.toml against the folder,
# then "exit <status>".
own_pins_judge_as_expected() {
  found=0
  for case in tests/own-pins/*/; do
    [ -d "${case}project" ] || continue
    found=1
    run --project "${case}project" .
    actual="$(cat "$out")
exit $status"
    if [ "$actual" != "$(cat "${case}expected")" ]; then
      echo "  ${case} printed:"
      echo "$actual" | sed 's/^/    /'
      return 1
    fi
  done
  [ "$found" -eq 1 ]
}
check "this repository's pins judge each tests/own-pins case as it expects" \
  own_pins_judge_as_expected

key_exact_passes() {
  run --project "$projects/key-exact" "$fixtures/judge-key"
  exits 0 && prints "BASE-1 rust-toolchain.toml pass"
}
check "a key pin passes a quoted exact release with a comment after it" \
  key_exact_passes

key_inexact_fails() {
  run --project "$projects/key-inexact" "$fixtures/judge-key"
  exits 1 && prints "BASE-1 rust-toolchain.toml fail"
}
check "a key pin fails a release of the wrong shape" key_inexact_fails

key_trailing_text_fails() {
  run --project "$projects/key-trailing-text" "$fixtures/judge-key"
  exits 1 && prints "BASE-1 rust-toolchain.toml fail"
}
check "a key pin fails text after the release" key_trailing_text_fails

missing_file_fails() {
  run --project "$projects/missing" "$fixtures/judge-key"
  exits 1 && prints "BASE-1 rust-toolchain.toml fail" && says "cannot be read"
}
check "a pin fails when its file is missing" missing_file_fails

line_crlf_passes() {
  run --project "$projects/line-crlf" "$fixtures/judge-line"
  exits 0 && prints "BASE-1 .node-version pass"
}
check "a first-line pin passes a release with its literal, a space and a CR" \
  line_crlf_passes

line_leading_fails() {
  run --project "$projects/line-leading" "$fixtures/judge-line"
  exits 1 && prints "BASE-1 .node-version fail"
}
check "a first-line pin fails a release after leading whitespace" \
  line_leading_fails

line_trailing_text_fails() {
  run --project "$projects/line-trailing-text" "$fixtures/judge-line"
  exits 1 && prints "BASE-1 .node-version fail"
}
check "a first-line pin fails text after the release" line_trailing_text_fails

prefix_no_space_passes() {
  run --project "$projects/prefix-no-space" "$fixtures/judge-prefix"
  exits 0 && prints "BASE-1 Package.swift pass"
}
check "a prefix pin passes //swift-tools-version:6.2" prefix_no_space_passes

prefix_spaced_passes() {
  run --project "$projects/prefix-spaced" "$fixtures/judge-prefix"
  exits 0 && prints "BASE-1 Package.swift pass"
}
check "a prefix pin passes // swift-tools-version: 6.2" prefix_spaced_passes

prefix_trailing_text_passes() {
  run --project "$projects/prefix-trailing-text" "$fixtures/judge-prefix"
  exits 0 && prints "BASE-1 Package.swift pass"
}
check "a prefix pin passes text after the release" prefix_trailing_text_passes

prefix_second_line_fails() {
  run --project "$projects/prefix-second-line" "$fixtures/judge-prefix"
  exits 1 && prints "BASE-1 Package.swift fail"
}
check "a first-line prefix pin fails a tools-version line that is not first" \
  prefix_second_line_fails

exit "$failed"
