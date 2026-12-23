#!/bin/sh
# Turns the results of CI's jobs into this repository's results file, a
# trew/results/v1 document on standard output. CI's `results` job runs it
# with each job's result, as GitHub Actions reports it in `needs`:
#
#   sh scripts/compliance-results.sh application=success library=success rule-groups=success pins=success python=success
#
# Each job is the case `gates/<job>` of standards.toml's suite `gates`.
# The `python` job's steps also check the python-standards rules in
# `python_rules`, so each takes that job's result and is printed before the
# cases.
# `success` is `pass`, `failure` is `fail`, and `cancelled` and `skipped`
# are `not_run` with the code `rust-standards::gates::<result>`.
# The script refuses an unknown job, an unknown result, and a job that is
# missing or given twice: it exits with 2, says why on standard error and
# prints nothing on standard output. Every string it prints is fixed, so it
# needs no JSON escaping.
set -eu

# The jobs that are the cases of the suite `gates`, in the order printed.
jobs="application library rule-groups pins python"
# The python-standards rules that the `python` job checks, in the order
# printed: its lock, lint, format, types and tests steps. The `pins` job also
# runs tests/pins.sh for PY-6, and its own case gates/pins carries that
# result into the Tests group. trew judges PY-1, a version pin, itself.
python_rules="PY-2 PY-3 PY-4 PY-5 PY-6"
# The first segment of each not_run code.
code=rust-standards

refuse() {
  echo "compliance-results: $1" >&2
  exit 2
}

# Each given job, and each job with its result, as space-separated words.
given=" "
results=" "
for argument in "$@"; do
  case "$argument" in
    *=*) ;;
    *) refuse "the argument '$argument' is not <job>=<result>" ;;
  esac
  job="${argument%%=*}"
  result="${argument#*=}"
  case "$job" in
    "" | *[!a-z0-9-]*) refuse "the job '$job' is not a case of the suite gates; the cases are: $jobs" ;;
  esac
  case " $jobs " in
    *" $job "*) ;;
    *) refuse "the job '$job' is not a case of the suite gates; the cases are: $jobs" ;;
  esac
  case "$given" in
    *" $job "*) refuse "the job '$job' is given twice" ;;
  esac
  case "$result" in
    success | failure | cancelled | skipped) ;;
    *) refuse "the job '$job' has the result '$result'; a result is success, failure, cancelled or skipped" ;;
  esac
  given="$given$job "
  results="$results$job=$result "
done

for job in $jobs; do
  case "$given" in
    *" $job "*) ;;
    *) refuse "the job '$job' has no result; give $job=<result>" ;;
  esac
done

# The result the job $1 was given.
result_of() {
  result="${results#* "$1"=}"
  result="${result%% *}"
}

entries=""

# Appends the entry of the rule or case $1 that the job $2 judged with $3.
add() {
  case "$3" in
    success) entry="{\"id\": \"$1\", \"result\": \"pass\"}" ;;
    failure) entry="{\"id\": \"$1\", \"result\": \"fail\", \"output\": \"the $2 job failed; its log in this workflow run says why\"}" ;;
    *) entry="{\"id\": \"$1\", \"result\": \"not_run\", \"code\": \"$code::gates::$3\", \"message\": \"The $2 job was $3, so this run did not judge it.\"}" ;;
  esac
  entries="$entries${entries:+,
}    $entry"
}

result_of python
for rule in $python_rules; do
  add "python-standards/$rule" python "$result"
done
for job in $jobs; do
  result_of "$job"
  add "gates/$job" "$job" "$result"
done

printf '{\n  "schema": "trew/results/v1",\n  "rules": [\n%s\n  ]\n}\n' "$entries"
