# Builds

This document is guidance for making a project's builds faster without
making them wrong. No project is judged against it. BASE-59 and BASE-60 in
[profiles/base.md](../profiles/base.md) are the only build-speed rules,
because only they were measured on crumbkit's repositories and have a check.
Each topic below says what Cargo does by default, when a change is worth
trying, and how to measure it before the project adopts it. The facts were
checked against Cargo 1.100.

## Measuring a change

A setting is worth adopting only when a measurement shows it helps the
project. Measure the same way every time:

- Time the build kind the setting affects: a clean test build
  (`cargo nextest run --workspace --all-features --no-run` after
  `cargo clean -p` for each workspace member), an edit rebuild (one changed
  line in a core file), the test run, or a release build.
- Run the baseline and the candidate one after the other on the same
  machine, and compare paired differences. GitHub's runners of one label
  have different CPUs, so a difference between two runs on two runners can
  be larger than the effect being measured.
- Repeat at least five times per arm, and alternate the arms' order.
- On a shared or busy machine, wait until the load is low, and record it.
- Set every setting that the person's own `~/.cargo/config.toml` may change
  explicitly with `--config`, such as `profile.dev.debug` and `build.jobs`,
  so a personal setting does not decide the result. Set `RUSTC_WRAPPER=`
  empty unless the wrapper is what is measured.
- Use wall time, such as `/usr/bin/time -p`. A compiler cache's server does
  work outside the measured process, so the process's CPU time misses it.
- Check that every test passes in both arms with the same test count.
- `cargo build --timings` writes an HTML report of each unit's compile time
  and the critical path. It is the tool for finding where a build spends its
  time on stable Rust.

## Linkers

Since Rust 1.90, `x86_64-unknown-linux-gnu` links with the LLD linker that
ships with Rust, so GitHub's `ubuntu-24.04` runners already use it. Other
Linux targets, including `aarch64-unknown-linux-gnu` on Arm runners, still
use the system linker; a project opts in to the bundled LLD there, and checks
in CI that the link used it. On macOS the default is Apple's linker, which
is multithreaded; mold's macOS support is in beta and wild has no Mach-O
support, so keep the default.

A faster linker such as mold helps most in test builds, which link one
binary per test target, and in edit rebuilds, where the link is a large part
of the work. It adds a pinned tool to install, and may not support every C
or C++ dependency.

How to measure: time a clean test build with the default and with the
candidate linker on the same runner, for example with
`RUSTFLAGS="-C link-arg=-fuse-ld=mold"`. RUSTFLAGS changes every unit, so
each arm builds its own dependencies first. A wrapper around `cc` that logs
each link's duration separates link time from compile time.

## Incremental compilation

Cargo compiles workspace members incrementally in `dev` and `test` builds,
which makes an edit rebuild faster and fills target/ with incremental
files. Since Cargo 1.99, incremental compilation is off when the `CI`
environment variable is set, which GitHub's runners set, so a workflow
needs no `CARGO_INCREMENTAL: 0`. With incremental compilation off, the
default `codegen-units` for `dev` is 16 in place of 256.

How to measure: build the tests, change one line in a core file, and time
the rebuild with `--config build.incremental=true` and `false`. Record the
size of target/ in both arms.

## Compiler caches

sccache caches the compiles of crates that are not incremental and do not
link, which in a development build means dependencies. It does not cache
workspace members, binaries, test binaries or, by default, proc-macro
crates. It can return a stale result when a proc macro reads a file it did
not declare.

Use a compiler cache on a person's own machine if it helps there, and set it
up in the person's own configuration, never in the repository. In CI the
lane's dependency cache already restores dependencies in one archive, and a
compiler cache's many small entries count against the same storage limit.

How to measure: time a clean test build in a second checkout of the same
commit with no wrapper and with a warm cache. Use a separate cache folder
and server for the measurement, so it does not disturb the cache the
machine already uses, and record the hit count.

## Shared target directories

Cargo locks the build directory for each build, so two checkouts that share
one `CARGO_TARGET_DIR` wait for each other, and workspace members rebuild
whenever the two checkouts are on different commits. `build.build-dir`
(stable since Cargo 1.91) moves intermediate files out of target/, which
keeps a checkout small, but it shares nothing between checkouts and saves
no time. Keep one target/ per checkout, and delete it when the checkout is
no longer used.

How to measure: build two checkouts on different commits at once with a
shared directory and with separate ones, and record the time each build
waited for the lock, the rebuild time and the disk used.

## The macOS Developer Tools setting

macOS scans each new executable the first time it runs, and a build runs a
new executable for every build script and every test binary. Nicholas
Nethercote measured build scripts at 0.48 to 3.88 s each with the scan and
0.06 to 0.14 s without it ("Faster Rust builds on Mac", 2025). Adding the
terminal, or the app that starts the builds, to System Settings, Privacy &
Security, Developer Tools turns the scan off for programs that app starts.
nextest's macOS notes add that a terminal multiplexer must be listed too.
This turns off a malware scan, so it is each person's own choice for their
own machine, and never a repository setting.

How to measure: on a quiet machine, time a clean
`cargo test --no-run --timings`, whose report shows each build script's run
time, and a `cargo nextest run`, five times with the app listed and five
times without.

## Dependency opt-levels

`[profile.dev.package."*"] opt-level = 1`, or a higher level for named
crates, makes the clean build slower and makes tests that spend their time
inside a dependency, such as hashing or compression, faster. It changes only
speed, in both directions.

How to measure: time a clean test build plus the test run, before and
after. Adopt it only when the sum falls.

## Proc macros and build scripts

Cargo builds build scripts and proc macros with `opt-level = 0` and no debug
information (`[profile.dev.build-override]`). Raising that opt-level helps
only a proc macro that does heavy work at compile time, and can make a
dependency build twice. `cargo build --timings` shows each build script's
run and each proc macro's compile.

## Workspace splits

Splitting a large crate lets more of it compile in parallel and lets an
edit rebuild less of it. It can also make a clean build slower, because
there are more crates to compile and link metadata for.

How to measure: run `cargo build --timings` before and after the split, and
compare the clean build, an edit rebuild in the split crate, and the
critical path in the report.

## Integration-test binaries

Each file directly under a package's `tests/` folder is its own test binary,
and each binary links the whole dependency graph again. One binary per
package, with each file a module of `tests/<name>/main.rs` and
`autotests = false`, links less. Under nextest every test still runs in its
own process. Under `cargo test`, tests of one binary share a process: its
ID, statics, environment, current directory, and any temporary folders named
after the process ID. A test that runs its own binary again by test name
must change that name.

How to measure: time a clean test build with each layout, and check that
both report the same number of tests under nextest and under `cargo test`.

## Release-profile build time

`lto`, `codegen-units` and `strip` decide how long a release build takes as
well as the binary's speed and size; `lto = "fat"` and `codegen-units = 1`
build slowest. They change the shipped program, so the project records them
in the map's `release-profile` decision (BASE-27), not as a speed setting.

How to measure: run `cargo build --release --timings` for each choice, and
record the build time, the binary's size and any benchmark the project has.

## Runner size and test partitioning

Public repositories get 4 cores on GitHub's `ubuntu-24.04` runners, and
private repositories 2. When the test run is longer than the test build,
splitting the run saves more than any compile setting: nextest builds an
archive once with `cargo nextest archive`, and each job runs one part with
`--partition count:<n>/<total>`. A larger runner costs money; more jobs
cost runner minutes.

How to measure: record the lane's time for each partition count, including
the time each job spends restoring the cache and unpacking the archive.

## A cache written only from main

The lane restores a dependency cache on every run, and only a run on the
default branch writes it (`save-if` in
[rust-lane.yml](../.github/workflows/rust-lane.yml)). GitHub scopes a
pull request's cache to its merge ref, so a pull request's save would help no
other pull request, and would use the repository's cache storage, 10 GB by
default. Entries unused for 7 days are deleted. The cache's key covers every
`Cargo.toml`, so a change to a profile, such as BASE-59's, makes every run
miss the cache once, until main writes a new entry. A cache holds only
dependency output, and every check still runs, so a stale entry costs time
and never hides a failure.

How to measure: record the restore step's time and the cache's size from
the main run's log, before and after a change that affects the size, such
as BASE-59.
