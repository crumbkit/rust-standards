# Lanes

This document lists the checks that run on every pull request of a project
that adopts rust-standards, and the checks that run on a schedule or at
release.

## Pull-request lane

Every project runs these steps on each pull request (BASE-25). CI and any
local task runner use the same step names, so a failure reads the same in
both places.

A project runs the lane by calling the shared workflow
[.github/workflows/rust-lane.yml](../.github/workflows/rust-lane.yml) from a job
named `lane`, so every project's pull request shows the same check,
`lane / lane`. [templates/ci.yml](../templates/ci.yml) is such a caller. A
project names the workflow at the commit of this repository that its map's
`standards.commit` names, and adds only the jobs its app needs, such as a
macOS build. The shared workflow installs one version of each tool, runs on
`ubuntu-24.04`, and takes five inputs.

| Input | Default | Effect |
| --- | --- | --- |
| `library` | `false` | `true` adds the `rustdoc` and `features` steps, for a project that adopts `library` |
| `timeout-minutes` | `10` | the lane's time budget, which the map's `lanes` decision states |
| `working-directory` | `.` | the directory of the Cargo workspace, relative to the repository's root |
| `map` | `rust-standards.toml` | the adoption map, relative to the repository's root, which the `drift` step reads |
| `drift` | empty | a `bin/drift` in the checkout that the `drift` step runs in place of the download; only this repository's self-test sets it |

Within one job the steps run cheapest first, so a pull request fails as early
as it can. `format`, `drift`, `debug profile`, `workflows` and `secrets` read only
the source and run before anything fetches or builds dependencies. `deny`
and `shear` read the dependency sources, so they run after those are fetched
and before `clippy`. `rebuild` runs right after `tests`, so it repeats a test
build whose artifacts are all in place.

| Step | Command | Runs when |
| --- | --- | --- |
| `format` | `cargo fmt --check` | always |
| `drift` | `python3 drift --map <map> .`, with [bin/drift](../bin/drift) downloaded from the commit that the map's `standards.commit` names; fails when a drift step fails ([docs/rules.md](rules.md#check-tiers)) | always |
| `debug profile` | a Python script that reads the root `Cargo.toml`, and `.cargo/config.toml` and `.cargo/config` in the workspace's directory and each parent up to the checkout's root, and names each BASE-59 key that differs, with the values it accepts | always |
| `workflows` | `zizmor .` | always |
| `secrets` | `gitleaks git --log-opts=<commits>`, where `<commits>` are the commits that the pull request or push adds | always |
| `deny` | `cargo deny --locked check bans licenses sources` | always |
| `shear` | `cargo shear` | always |
| `clippy` | `CARGO_BUILD_WARNINGS=deny cargo clippy --locked --workspace --all-targets --all-features` | always |
| `tests` | `cargo nextest run --locked --workspace --all-features` | always |
| `rebuild` | an empty commit in the runner's checkout, then `cargo nextest run --locked --workspace --all-features --no-run --cargo-message-format json`; fails listing each artifact whose `fresh` is `false` (BASE-60) | always |
| `doctests` | `cargo test --locked --doc --workspace --all-features` | cargo metadata reports a target with doctests, because Cargo refuses `--doc` without one |
| `rustdoc` | `RUSTDOCFLAGS="-D warnings" cargo doc --locked --workspace --no-deps` | the project uses `lints/library.toml` |
| `features` | `CARGO_BUILD_WARNINGS=deny cargo hack clippy --locked --workspace --each-feature --all-targets` | the project adopts `library` (LIB-5) |

The shared workflow runs these steps in this order. It checks for a target
with doctests itself, and runs `rustdoc` and `features` when the caller passes
`library: true`. The `rebuild` step's commit stays in the runner's checkout
and is never pushed. nextest prints Cargo's JSON messages on standard output
only when `--cargo-message-format json` is passed. gitleaks reads
`.gitleaks.toml` and `.gitleaksignore` at the repository's root, so a
project clears a false alarm with an entry in its own `.gitleaksignore`.

In this repository, every pull request's self-test run ends with three
failed jobs, `fault-no-profile / lane`, `fault-rebuild / lane` and
`fault-production-effect / lane`, because each runs the lane on a broken
copy of the fixture, so `gh pr checks --watch` never reports success. The
`faults` job checks that each of them failed at its own step, so read the
required checks and `faults` by name.

## Scheduled and release checks

These checks run outside the pull-request lane, because their result can
change while the project does not.

| Check | Command | Runs |
| --- | --- | --- |
| `advisories` | `cargo deny --locked check advisories` | daily on main, and in the release lane, which it blocks (BASE-29) |
| `auditable` | `cargo auditable build --locked --release` | in the release lane, for each shipped binary (BASE-30) |
| `semver` | `cargo semver-checks` | in the release lane of a library (LIB-7) |
