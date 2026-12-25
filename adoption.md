# Adoption map

A project that adopts these standards keeps `rust-standards.toml` at its
root. The map says which profiles the project adopts, where it meets the
rules that need a local owner, which choices it made where a rule leaves one
open, and where it breaks a rule.
[examples/notekeeper.toml](examples/notekeeper.toml) is a worked example.

## Tables

| Table | Holds | Required |
| --- | --- | --- |
| `schema` | `"rust-standards/adoption/v1"` | yes |
| `standards` | `version`, and the `commit` of this repository that the map was last reviewed against | yes |
| `profiles` | the adopted profiles, always including `"base"` | yes |
| `[[binding]]` | `rule`, `owners` (files), `checks`, `note`: where the project meets a rule | for BASE-24 when the project calls `expose_secret`; for SVC-12, naming the owner of each external store or service, when it adopts `service`; optional for any other rule |
| `[[decision]]` | a choice that a rule leaves to the project | see below |
| `[[exception]]` | `rule`, `paths`, `items`, `owner`, `reason`, `correction` | for each place that breaks a rule |

## Decisions

A decision has four fields, and none may be empty. `requirement` and
`purpose` have the names and meanings of the fields of a Board control
(`controls/control/v1`), so a board that mounts the project can hold the
decision as a control without renaming them.

- `id`: one of the names in the table below, or a name the project chooses
  for a rule it sets itself.
- `requirement`: what the project does.
- `purpose`: why it does that, and, for a check that nothing waits for, the
  failure the check catches and why finding it after merge is safe.
- `realizations`: the files that carry the decision out. Each path exists.
  A Board control that holds the decision lists them in `applies_to`.

| Decision | Required when | `requirement` states |
| --- | --- | --- |
| `lanes` | always (BASE-25) | each lane: what runs, its trigger, what waits for it, and the pull-request lane's time budget |
| `unsafe` | the project uses `unsafe` (BASE-3) | the modules that use it and the invariant each one upholds |
| `release-profile` | the project ships a binary (BASE-27) | the `lto`, `codegen-units` and `strip` settings of `[profile.release]` |

- The project's pull-request lane is a job named `lane` that calls the
  shared workflow, as [templates/ci.yml](templates/ci.yml) does. The `uses:`
  line names this repository's
  `.github/workflows/rust-lane.yml` at the commit that `standards.commit`
  names, so taking a new version moves both together. The job's check is
  `lane / lane`.
- A merge waits for a check only when branch protection requires it. The
  `lanes` decision names the required checks, and a reviewer compares them
  with branch protection, because the repository's files do not show it. A
  project that moves its lane to the shared workflow changes the required
  check to `lane / lane` in the same change, because a pull request otherwise
  waits for a check that never reports. The same change renames the check in
  the map's `lanes` decision, so the decision still matches branch protection.
- A project may record any stricter rule it sets for itself, such as a lower
  file length limit, as a decision.

## Exceptions

- An exception covers one rule at the listed `paths` (files, or directories
  ending in `/`) or `items` (baseline entries such as
  `lint:clippy::too_many_lines` or `deny:licenses.allow:MPL-2.0`).
- An exception lists at least one path or item.
- `owner` names the person who removes the exception. `reason` says why the
  rule is broken. `correction` says what removes the exception.
- An exception whose paths no longer exist, or that covers nothing, is
  deleted in the change that makes it stale.
- A lint suppressed at the code with `#[expect(lint, reason = "...")]`
  needs no exception. The attribute's reason is the record (BASE-2).

## Taking a version that adds a lint

A project's lint table is its own copy of
[baseline/lints/base.toml](baseline/lints/base.toml), so a new lint reaches
the project only when the project copies it. The project takes the version
in a change of its own.

1. Run `git diff <old> <new> -- profiles baseline adoption.md .github/workflows/rust-lane.yml` in this
   repository, where `<old>` is the map's `standards.commit` and `<new>` is
   the commit the project takes. Stop and ask the project's owner when the
   map names a profile that `<new>` lacks. The project takes or excepts every
   other change that the diff shows, in this same change. Then set
   `standards.version` and `standards.commit` in `rust-standards.toml` to the
   new version, and move the commit on the `lane` job's `uses:` line to
   `<new>`. Until the first tag exists, `standards.version` holds
   `"draft"` and `standards.commit` names the commit the project takes.
2. Copy the new lint into the project's `[workspace.lints]` table at
   `"warn"`, and run the `clippy` step without `CARGO_BUILD_WARNINGS=deny` to
   count the lint's firings. A run at `"deny"` undercounts, because an error
   in one crate stops every crate that depends on it. Then set the lint to
   `"deny"`.
3. Handle each firing in one of three ways. Fix the code, keep the code with
   `#[expect(lint, reason = "...")]`, or weaken the lint in the project's
   table and record the weakening as an exception. For BASE-56 the attribute
   names the lint that reported the arm. It goes on the statement that holds
   the match, or on the tail expression when the match is in a function's
   tail, and never on an arm. When the compiler
   refuses the attribute there or reports it unused, bind the match with
   `let` and put the attribute on that `let`. Bind the whole expression
   instead when moving the match would change when or how often it runs, or
   how long a temporary in its scrutinee lives. A whole expression of type
   unit is bound with `let () =`. To fix an arm on another crate's
   `#[non_exhaustive]` enum, name the variant that Clippy reports in an arm
   that does not include `_`, and keep the separate `_` or binding arm after
   it. Do not take Clippy's suggestion `E::C | _` or `other @ E::C | _`,
   because Clippy never reports that or-pattern again. When a named arm
   needs the value, write the variant without an `@` binding and use the
   matched variable in the arm's body, because Clippy does not count
   `other @ Variant` as naming the variant.

BASE-56 has two lints, `clippy::wildcard_enum_match_arm` and
`clippy::match_wildcard_for_single_variants`. A project that took the first
lint at an earlier commit still has the second lint to take when it moves
`standards.commit` to a commit that denies it, and it takes that lint by the
steps above. The second lint reports arms that the first lint does not, so
the first lint's count says nothing about the second lint's firings.

A project weakens each lint on its own, and the other lint still reports its
arms. A project that weakens `clippy::wildcard_enum_match_arm` sets the lint
to `"allow"` in its table and records this exception. `"warn"` is no weaker
than `"deny"`, because CI fails on any warning (BASE-1). A project that
weakens `clippy::match_wildcard_for_single_variants` does the same and names
`lint:clippy::match_wildcard_for_single_variants` in `items`. A project that
weakens both lints may list both in one exception.

```toml
[[exception]]
rule = "BASE-56"
items = ["lint:clippy::wildcard_enum_match_arm"]
owner = "Luke Randall"
reason = "The project had 31 wildcard arms on enums when it took this version."
correction = "Fix the wildcard arms and set the lint back to deny."
```

## Taking the version that withdraws review rules

This version withdraws 21 rules that only a reviewer checked. It moves
the content of four of them into rules that stay, and keeps one as advice
for writing rules. A project takes it in a
change of its own, by step 1 of the section above, and then moves each
binding and exception of a withdrawn rule as the table says
([docs/rules.md](docs/rules.md#versions)).

| Withdrawn rule | What the project does with its bindings and exceptions |
| --- | --- |
| BASE-31, BASE-32 | moves them to BASE-42, which now holds both rules |
| SVC-7 | moves them to BASE-34, which now holds the deadline of each outbound call and of a service's operations |
| BASE-51 | moves a deadline binding and a resend binding to BASE-34, and a binding that names the HTTP client module to BASE-5 |
| BASE-43 | moves them to BASE-57, when the value's state is known only at run time; deletes them otherwise |
| BASE-55 | deletes them; [docs/rules.md](docs/rules.md#writing-a-limit) keeps its content as advice |
| BASE-33, BASE-36 to BASE-41, BASE-46 to BASE-49, BASE-52, BASE-53, PROC-3, CLI-9 | deletes them |

BASE-34 now holds SVC-7's rule that a service derives each deadline from
the inbound request's deadline. BASE-57 no longer cites BASE-43, and its scope is the same. No rule
gains a check that can fail the project's build, so taking this version
changes no lint and no lane.

## Taking the version that adds lints for locks, channels, logging and secrets

This version adds clippy.toml entries and lints that can fail the project's
build. A project takes it in a change of its own, by the steps of
[Taking a version that adds a lint](#taking-a-version-that-adds-a-lint): it
copies the entries of each profile it adopts into its clippy.toml and the
library lints into its lint table, counts the firings, and handles each
one.

| Rule | Profile | What fires |
| --- | --- | --- |
| BASE-24 | base | `expose_secret` and `expose_secret_mut` outside the files of the map's BASE-24 binding |
| BASE-50 | base | `std::sync::Mutex`, `std::sync::RwLock` and `PoisonError::into_inner` outside each lock's owning module |
| SVC-8 | service | `std::sync::mpsc::channel` and `tokio::sync::mpsc::unbounded_channel` |
| SVC-9 | service | the `log` crate's macros |
| LIB-8 | library | `thread_local!` and the `std::sync::atomic` types |
| LIB-9 | library | a public struct or enum without `#[non_exhaustive]` (`exhaustive_structs`, `exhaustive_enums`) |

An atomic that a value owns, such as a cancellation flag inside a struct,
fires the LIB-8 entry too; it keeps an `#[expect]` whose reason says the
state is not global.
Clippy reports `thread_local!` at the crate root, so only a crate-level
`#![expect(clippy::disallowed_macros)]` suppresses it. That attribute also
hides every other disallowed macro in the crate, such as a print or `log`
macro, so put it only in a crate root that holds nothing but the
thread-local code, such as its own small crate.

## Taking the version that checks the debug profile and rebuilds

This version adds BASE-59 and BASE-60, and two lane steps that can fail the
project's pull requests: `debug profile` and `rebuild`
([docs/lanes.md](docs/lanes.md)). A project takes it in a change of its own,
by step 1 of the section above, and in the same change:

1. Adds `[profile.dev] debug = "line-tables-only"` and
   `[profile.dev.package."*"] debug = false` to the root `Cargo.toml`, and
   removes any `[profile.test]` or `.cargo/config.toml` key that sets either
   to another value.
2. Builds the tests, makes an empty commit, and builds them again with
   `cargo nextest run --workspace --all-features --no-run --cargo-message-format json`.
   For each artifact whose `fresh` is `false`, it changes the build script
   that caused it so that the script declares what it reads, watches only files that
   exist, and runs git only when Cargo's `PROFILE` is `release`.

The new profile changes the key of the lane's dependency cache, so the
project's runs miss the cache until main writes a new entry.

## Taking the version that runs the drift check

This version adds the lane's `drift` step, which runs
[bin/drift](bin/drift) and can fail the project's pull requests
([docs/lanes.md](docs/lanes.md)). The step reads `rust-standards.toml` at
the repository's root; a project whose map is elsewhere passes `map` to the
lane. A project takes the version in a change of its own, by step 1 of the
section above, and in the same change runs
`python3 bin/drift --map <map> <workspace>` from a checkout of this
repository at the new commit. It fixes each problem the command lists, or
records an exception whose `paths` cover it.

## The index

A repository that writes this standard's index with trew's
`scripts/write-index` passes it two commits. `rust-standards=` is the commit
that the map's `standards.commit` names. `standards=` is the commit of
crumbkit/standards that
[crumbkit/standards' adoption.md](https://github.com/crumbkit/standards/blob/main/adoption.md#1-commit-the-index)
names: the commit of its `main` branch that the repository reviewed, and the
same commit in every index the repository holds.
