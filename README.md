# rust-standards

These are the rules that Luke Randall's open-source Rust projects follow.
They are opinionated on purpose. Each rule says what to do, gives a reason
when the reason is not obvious, and names the cheapest check that enforces
it.

The rules are a draft. Nothing here is versioned or tagged yet.

## Index

```text
README.md                      profiles, lanes, check tiers, where rules apply, versions
.github/workflows/
├── rust-lane.yml              the shared pull-request lane that every project calls
└── self-test.yml              runs rust-lane.yml on tests/fixture and checks each rule's group
AGENTS.md                      rules for editing this repository
adoption.md                    the rust-standards.toml format
profiles/
├── base.md                    BASE-*  every project
├── cli.md                     CLI-*   programs that people or agents run from a shell
├── library.md                 LIB-*   crates that other crates depend on
├── service.md                 SVC-*   network services
├── child-process.md           PROC-*  projects that start other programs
└── durable-state.md           DUR-*   files that must survive a crash or an upgrade
baseline/
├── lints/base.toml            [workspace.lints] for every project
├── lints/library.toml         lints that the library profile adds
├── clippy/base.toml           clippy.toml entries for every project
├── clippy/<profile>.toml      clippy.toml entries that a profile adds
├── deny.toml                  cargo-deny configuration
└── nextest.toml               .config/nextest.toml
templates/
├── ci.yml                     a GitHub Actions workflow that calls the shared lane and runs the advisory check
├── dependabot.yml             weekly updates of every pin except the lane's commit, which moves by hand with standards.commit (BASE-26, BASE-58)
└── rust-toolchain.toml        an exact toolchain pin (BASE-58)
examples/
└── notekeeper.toml            a worked adoption map for a small CLI
tests/
└── fixture/                   a crate that meets the baseline, for the self-test
```

## Profiles

- A project adopts `base` and every other profile that describes it.
- A project ignores the rules of a profile it does not adopt.
- A project's `clippy.toml` is the union of the fragments of the profiles it
  adopts.
- A project may use a baseline file from a profile it does not adopt, such
  as `lints/library.toml`. Using the file adopts none of that profile's rules.

## Pull-request lane

Every project runs these steps on each pull request (BASE-25). CI and any
local task runner use the same step names, so a failure reads the same in
both places.

A project runs the lane by calling the shared workflow
[.github/workflows/rust-lane.yml](.github/workflows/rust-lane.yml) from a job
named `lane`, so every project's pull request shows the same check,
`lane / lane`. [templates/ci.yml](templates/ci.yml) is such a caller. A
project names the workflow at the commit of this repository that its map's
`standards.commit` names, and adds only the jobs its app needs, such as a
macOS build. The shared workflow installs one version of each tool, runs on
`ubuntu-24.04`, and takes three inputs.

| Input | Default | Effect |
| --- | --- | --- |
| `library` | `false` | `true` adds the `rustdoc` and `features` steps, for a project that adopts `library` |
| `timeout-minutes` | `10` | the lane's time budget, which the map's `lanes` decision states |
| `working-directory` | `.` | the directory of the Cargo workspace, relative to the repository's root |

Within one job the steps run cheapest first, so a pull request fails as early
as it can. `format`, `workflows` and `secrets` read only the source
and run before anything fetches or builds dependencies. `deny` and `shear`
read the dependency sources, so they run after those are fetched and before
`clippy`.

| Step | Command | Runs when |
| --- | --- | --- |
| `format` | `cargo fmt --check` | always |
| `workflows` | `zizmor .` | always |
| `secrets` | `gitleaks git --log-opts=<commits>`, where `<commits>` are the commits that the pull request or push adds | always |
| `deny` | `cargo deny --locked check bans licenses sources` | always |
| `shear` | `cargo shear` | always |
| `clippy` | `CARGO_BUILD_WARNINGS=deny cargo clippy --locked --workspace --all-targets --all-features` | always |
| `tests` | `cargo nextest run --locked --workspace --all-features` | always |
| `doctests` | `cargo test --locked --doc --workspace --all-features` | cargo metadata reports a target with doctests, because Cargo refuses `--doc` without one |
| `rustdoc` | `RUSTDOCFLAGS="-D warnings" cargo doc --locked --workspace --no-deps` | the project uses `lints/library.toml` |
| `features` | `CARGO_BUILD_WARNINGS=deny cargo hack clippy --locked --workspace --each-feature --all-targets` | the project adopts `library` (LIB-5) |

The shared workflow runs these steps in this order. It checks for a target
with doctests itself, and runs `rustdoc` and `features` when the caller passes
`library: true`. gitleaks reads `.gitleaks.toml` and `.gitleaksignore` at the
repository's root, so a project clears a false finding with an entry in its
own `.gitleaksignore`.

## Scheduled and release checks

These checks run outside the pull-request lane, because their result can
change while the project does not.

| Check | Command | Runs |
| --- | --- | --- |
| `advisories` | `cargo deny --locked check advisories` | daily on main, and in the release lane, which it blocks (BASE-29) |
| `auditable` | `cargo auditable build --locked --release` | in the release lane, for each shipped binary (BASE-30) |
| `semver` | `cargo semver-checks` | in the release lane of a library (LIB-7) |

## Check tiers

Every rule names its check. The tiers run from cheapest to most expensive.

| Tier | Where it runs | Cost |
| --- | --- | --- |
| `lint` | rustc or Clippy, in every build | nothing beyond the build |
| `tool` | one command in the pull-request lane | seconds |
| `drift` | a comparison of the project's files with the baseline | seconds |
| `test` | a test that the project writes | the test's runtime |
| `release` | the release lane | minutes |
| `review` | a reviewer reading the change | the reviewer's time |

- A rule uses the cheapest tier that can check it.
- A `review` rule moves to a cheaper tier as soon as a tool can check it.
- No drift check ships with these standards yet, and one is planned. It
  will be a command in this repository that compares a project's files with
  the baseline of the version that the project's map names, and with the map
  itself. Each project will pin the command at that version, so a new
  version of the check never changes another project's result. Until it
  ships, a reviewer checks each `drift` rule against the project's files.

## Concern groups

Each profile table has a Group column after its ID column. The column names
the rule's concern group, such as `language-version` for BASE-58, from the
list in [crumbkit/standards](https://github.com/crumbkit/standards)'
groups.toml, which every crumbkit language standard shares. A tool that
reports on rules can then show one concern across languages.

The `rule-groups` job in self-test.yml runs that repository's
`bin/rule-groups` at a pinned commit. It fails when a table with an ID
column has no Group column, or when a row's group is empty or not in the
list. To use a new group, add it to crumbkit/standards first, then move the
job's `STANDARDS_COMMIT`.

## Where a rule applies

Each `review` rule lists, in its "Where it applies" column, glob patterns
for the files whose changes it concerns. A pattern is relative to the
project's root. `**` alone matches every file. `**/` matches any number of
directories, including none. A trailing `/**`, as in `scripts/**`, matches
every file under that directory at any depth. `*` matches any characters
within one path segment. A set such as `[Jj]` matches one of the
characters it lists, and a set may hold a range such as `[a-z]`. A set is
never negated, with `[!...]` or `[^...]`, because tools disagree on which
form negates: SQLite's `GLOB` reads `[^...]` as a negation and `[!...]` as
a literal set, while shells and gitignore negate with `[!...]`. The column
uses only `*`, `**`, sets and literal characters; `?` and `{...}` do not
appear in it.

A tool may read a pattern more widely, and never more narrowly. Board's
generator expands each `**/` into two patterns before matching, one with
nothing in its place and one with `*/`, so `**/tests.rs` becomes
`tests.rs` and `*/tests.rs`. Board then reads each pattern as an SQLite
`GLOB`, in which `*` also matches `/`, so `crates/*.rs` also matches
`crates/store/src/lib.rs`.

- A tool can use the column to give an author only the rules for the files
  a change edits. Board's `controls.from-standards` turns each such rule into
  a control on those files.
- A pattern may cover more files than the rule concerns, and never fewer. A
  rule whose reach is unclear applies to `**`.
- A rule in a cheaper tier has no column, because its check names the rule
  when it fails.

## Versions

- A rule ID never changes meaning. A withdrawn rule keeps its ID and is
  marked withdrawn.
- A project names the version it follows in `rust-standards.toml`
  ([adoption.md](adoption.md)). Nothing upgrades a project automatically.
- A version that adds a lint names the lint and its rule in its commit
  message, and in its tag's notes once tags exist, so a project can count the
  lint's firings before it takes the version.
- A project takes a version that adds a lint in a change of its own, as
  [adoption.md](adoption.md#taking-a-version-that-adds-a-lint) describes.
- Each version will be a tag `v<version>` on main once the first version is
  released.
