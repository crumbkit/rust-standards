# How a rule is written

This document describes the parts of a rule that every profile shares: its
check tier, its concern group, where a review rule applies, and how versions
treat rules. Its last section is advice for writing a rule that sets a
limit.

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
- The drift check is `bin/drift`, a Python command in this repository. It
  compares a project's files with the baseline of the version that the
  project's map names, and with the map itself. Each step of the command
  checks one rule, or the drift half of a rule whose Check cell also names
  review. [rust-lane.yml](../.github/workflows/rust-lane.yml) downloads the
  command from the commit that the map names and runs it after `format`, so
  a new version of the check never changes another project's result. The
  download is tried three times, and the step fails when every try fails.
- A reviewer checks a `drift` rule against the project's files until
  `bin/drift` has a step for it. That step's name then replaces `drift` in
  the rule's Check cell. Until the command's first step is added, the
  command is not in this repository and the lane does not run it.

## Concern groups

Each profile table with an ID column has a Group column after it. The
column names the rule's concern group, such as `language-version` for
BASE-58, from the list in
[crumbkit/standards](https://github.com/crumbkit/standards)' groups.toml,
which every crumbkit language standard shares. A tool that
reports on rules can then show one concern across languages.

The `rule-groups` job in
[self-test.yml](../.github/workflows/self-test.yml) runs that repository's
`bin/rule-groups` at a pinned commit. It fails when a table with an ID
column has no Group column, or when a row's group is empty or not in the
list. To use a new group, add it to crumbkit/standards first, then move the
job's `STANDARDS_COMMIT`.

## Version pins

[profiles/pins.toml](../profiles/pins.toml) says where a project pins its
language version, as BASE-58 states it: the file, the place in the file and
the release's shape. trew copies it into each index and judges each pin
against the project's files. `bin/pins` describes the keys, and the `pins`
job in self-test.yml runs its tests.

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

A tool may read a pattern more widely, and never more narrowly. A tool
that matches with SQLite's `GLOB` can expand each `**/` into two patterns,
one with nothing in its place and one with `*/`, so `**/tests.rs` becomes
`tests.rs` and `*/tests.rs`. In a `GLOB`, `*` also matches `/`, so
`crates/*.rs` also matches `crates/store/src/lib.rs`.

- A tool can use the column to give an author only the rules for the files
  a change edits.
- A pattern may cover more files than the rule concerns, and never fewer. A
  rule whose reach is unclear applies to `**`.
- A rule in a cheaper tier has no column, because its check names the rule
  when it fails.

## Versions

- A rule ID never changes meaning. A withdrawn rule keeps its ID and is
  marked withdrawn.
- A withdrawn rule's row stays in its table with its ID and group, so an
  index written from a later commit still lists it. Its Rule cell starts
  with "Withdrawn." and names the rule that replaces it, or says that no
  rule replaces it. Its last cell, Check or Where it applies, says `none`.
  Its reason, if it had one, is removed.
- A project that takes a version that withdraws a rule moves each binding
  and exception of that rule to the rule that replaces it, or deletes it
  when no rule replaces it, in the same change.
- A project names the version it follows in `rust-standards.toml`
  ([adoption.md](../adoption.md)). Nothing upgrades a project automatically.
- A version that adds a lint names the lint and its rule in its commit
  message, and in its tag's notes once tags exist, so a project can count the
  lint's firings before it takes the version.
- A project takes a version that adds a lint in a change of its own, as
  [adoption.md](../adoption.md#taking-a-version-that-adds-a-lint) describes.
- Each version will be a tag `v<version>` on main once the first version is
  released.

## Writing a limit

This section is advice for a person who writes a rule that sets a limit,
such as a size, a time or a word budget. It was the rule BASE-55, and no
project is judged against it.

- Name the ordered steps that give growth a place to go, each under its own
  looser limit. A document past its word budget splits into a tree of topic
  documents with a cap on its nodes. A slow job moves to a slower lane with
  a time cap. Code past a size or complexity limit splits into modules or
  crates.
- Switching the limit off is never a step. The last step is always the
  owner's recorded decision to change or retire the limit.
- Set each threshold with a heuristic that can be run again, and measure it
  by activity in the governed scope instead of calendar time. Start with a
  lenient default until there is data.
