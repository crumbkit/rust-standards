#!/bin/sh
# check calls each test function by name, which shellcheck cannot follow.
# shellcheck disable=SC2329
# Tests scripts/compliance-results.sh, which turns the results of CI's jobs
# into the results file of standards.toml's suite `gates` and of the
# python-standards rules that the `python` job checks. Each test prints
# "ok" or "FAIL" with its name, and the script exits 1 when any test fails.
set -u
cd "$(dirname "$0")/.." || exit 2
out=$(mktemp)
err=$(mktemp)
trap 'rm -f "$out" "$err"' EXIT
failed=0
status=0

exits() { [ "$status" -eq "$1" ]; }
says() { grep -q -- "$1" "$err"; }
prints() { [ "$(cat "$out")" = "$1" ]; }
quiet() { [ ! -s "$out" ]; }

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

# results <argument>... runs the script, keeping its exit status in $status,
# its standard output in $out and its standard error in $err.
results() {
  sh scripts/compliance-results.sh "$@" >"$out" 2>"$err"
  status=$?
}

every_job_passes() {
  results application=success library=success rule-groups=success pins=success python=success
  exits 0 && prints '{
  "schema": "trew/results/v1",
  "rules": [
    {"id": "python-standards/PY-2", "result": "pass"},
    {"id": "python-standards/PY-3", "result": "pass"},
    {"id": "python-standards/PY-4", "result": "pass"},
    {"id": "python-standards/PY-5", "result": "pass"},
    {"id": "python-standards/PY-6", "result": "pass"},
    {"id": "gates/application", "result": "pass"},
    {"id": "gates/library", "result": "pass"},
    {"id": "gates/rule-groups", "result": "pass"},
    {"id": "gates/pins", "result": "pass"},
    {"id": "gates/python", "result": "pass"}
  ]
}'
}

a_failed_job_fails_its_case() {
  results python=success pins=success rule-groups=success library=failure application=success
  exits 0 && prints '{
  "schema": "trew/results/v1",
  "rules": [
    {"id": "python-standards/PY-2", "result": "pass"},
    {"id": "python-standards/PY-3", "result": "pass"},
    {"id": "python-standards/PY-4", "result": "pass"},
    {"id": "python-standards/PY-5", "result": "pass"},
    {"id": "python-standards/PY-6", "result": "pass"},
    {"id": "gates/application", "result": "pass"},
    {"id": "gates/library", "result": "fail", "output": "the library job failed; its log in this workflow run says why"},
    {"id": "gates/rule-groups", "result": "pass"},
    {"id": "gates/pins", "result": "pass"},
    {"id": "gates/python", "result": "pass"}
  ]
}'
}

a_job_that_did_not_run_is_not_run() {
  results application=cancelled library=skipped rule-groups=success pins=success python=success
  exits 0 && prints '{
  "schema": "trew/results/v1",
  "rules": [
    {"id": "python-standards/PY-2", "result": "pass"},
    {"id": "python-standards/PY-3", "result": "pass"},
    {"id": "python-standards/PY-4", "result": "pass"},
    {"id": "python-standards/PY-5", "result": "pass"},
    {"id": "python-standards/PY-6", "result": "pass"},
    {"id": "gates/application", "result": "not_run", "code": "rust-standards::gates::cancelled", "message": "The application job was cancelled, so this run did not judge it."},
    {"id": "gates/library", "result": "not_run", "code": "rust-standards::gates::skipped", "message": "The library job was skipped, so this run did not judge it."},
    {"id": "gates/rule-groups", "result": "pass"},
    {"id": "gates/pins", "result": "pass"},
    {"id": "gates/python", "result": "pass"}
  ]
}'
}

an_unknown_job_is_refused() {
  results application=success library=success rule-groups=success pins=success python=success standards-gate=success
  exits 2 && quiet && says "the job 'standards-gate' is not a case of the suite gates; the cases are: application library rule-groups pins python"
}

two_jobs_in_one_argument_are_refused() {
  results "application library=success" rule-groups=success pins=success python=success
  exits 2 && quiet && says "the job 'application library' is not a case of the suite gates"
}

an_unknown_result_is_refused() {
  results application=success library=neutral rule-groups=success pins=success python=success
  exits 2 && quiet && says "the job 'library' has the result 'neutral'"
}

a_missing_job_is_refused() {
  results application=success library=success rule-groups=success pins=success
  exits 2 && quiet && says "the job 'python' has no result; give python=<result>"
}

a_job_given_twice_is_refused() {
  results application=success library=success rule-groups=success pins=success python=success library=failure
  exits 2 && quiet && says "the job 'library' is given twice"
}

an_argument_without_a_result_is_refused() {
  results application=success library rule-groups=success pins=success python=success
  exits 2 && quiet && says "the argument 'library' is not <job>=<result>"
}

a_failed_python_job_fails_the_rules_it_checks() {
  results application=success library=success rule-groups=success pins=success python=failure
  exits 0 && prints '{
  "schema": "trew/results/v1",
  "rules": [
    {"id": "python-standards/PY-2", "result": "fail", "output": "the python job failed; its log in this workflow run says why"},
    {"id": "python-standards/PY-3", "result": "fail", "output": "the python job failed; its log in this workflow run says why"},
    {"id": "python-standards/PY-4", "result": "fail", "output": "the python job failed; its log in this workflow run says why"},
    {"id": "python-standards/PY-5", "result": "fail", "output": "the python job failed; its log in this workflow run says why"},
    {"id": "python-standards/PY-6", "result": "fail", "output": "the python job failed; its log in this workflow run says why"},
    {"id": "gates/application", "result": "pass"},
    {"id": "gates/library", "result": "pass"},
    {"id": "gates/rule-groups", "result": "pass"},
    {"id": "gates/pins", "result": "pass"},
    {"id": "gates/python", "result": "fail", "output": "the python job failed; its log in this workflow run says why"}
  ]
}'
}

a_skipped_python_job_leaves_its_rules_not_run() {
  results application=success library=success rule-groups=success pins=success python=skipped
  exits 0 && prints '{
  "schema": "trew/results/v1",
  "rules": [
    {"id": "python-standards/PY-2", "result": "not_run", "code": "rust-standards::gates::skipped", "message": "The python job was skipped, so this run did not judge it."},
    {"id": "python-standards/PY-3", "result": "not_run", "code": "rust-standards::gates::skipped", "message": "The python job was skipped, so this run did not judge it."},
    {"id": "python-standards/PY-4", "result": "not_run", "code": "rust-standards::gates::skipped", "message": "The python job was skipped, so this run did not judge it."},
    {"id": "python-standards/PY-5", "result": "not_run", "code": "rust-standards::gates::skipped", "message": "The python job was skipped, so this run did not judge it."},
    {"id": "python-standards/PY-6", "result": "not_run", "code": "rust-standards::gates::skipped", "message": "The python job was skipped, so this run did not judge it."},
    {"id": "gates/application", "result": "pass"},
    {"id": "gates/library", "result": "pass"},
    {"id": "gates/rule-groups", "result": "pass"},
    {"id": "gates/pins", "result": "pass"},
    {"id": "gates/python", "result": "not_run", "code": "rust-standards::gates::skipped", "message": "The python job was skipped, so this run did not judge it."}
  ]
}'
}

# Every rule that an index in standards/ puts in the group `testing`, whose
# title is Tests, gets a result, so the page's Tests cell reads current when
# the jobs ran. A rule that joins the group without a job to check it fails
# this test.
every_rule_of_the_tests_group_gets_a_result() {
  results application=success library=success rule-groups=success pins=success python=success
  exits 0 || return 1
  for index in standards/*.toml; do
    standard=$(sed -n 's/^standard = "\(.*\)"$/\1/p' "$index")
    # Rule ids hold no spaces, so the words of the list are the ids.
    rules=$(sed -n 's/^"\(.*\)" = "testing"$/\1/p' "$index")
    for rule in $rules; do
      grep -qF "{\"id\": \"$standard/$rule\", \"result\": \"pass\"}" "$out" || {
        echo "the rule $standard/$rule of the Tests group has no result" >"$err"
        return 1
      }
    done
  done
}

check "every job passes" every_job_passes
check "a failed job fails its case" a_failed_job_fails_its_case
check "a job that did not run is not_run" a_job_that_did_not_run_is_not_run
check "an unknown job is refused" an_unknown_job_is_refused
check "two jobs in one argument are refused" two_jobs_in_one_argument_are_refused
check "an unknown result is refused" an_unknown_result_is_refused
check "a missing job is refused" a_missing_job_is_refused
check "a job given twice is refused" a_job_given_twice_is_refused
check "an argument without a result is refused" an_argument_without_a_result_is_refused
check "a failed python job fails the rules it checks" a_failed_python_job_fails_the_rules_it_checks
check "a skipped python job leaves its rules not run" a_skipped_python_job_leaves_its_rules_not_run
check "every rule of the Tests group gets a result" every_rule_of_the_tests_group_gets_a_result

exit "$failed"
