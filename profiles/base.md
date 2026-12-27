# base

Every project follows these rules.

## lint

| ID | Group | Rule | Check |
| --- | --- | --- | --- |
| BASE-1 | `build` | Every crate inherits the workspace lint table from [baseline/lints/base.toml](../baseline/lints/base.toml), and CI fails on any warning. | `[lints] workspace = true`, `CARGO_BUILD_WARNINGS=deny` |
| BASE-2 | `build` | Suppress a lint with `#[expect(lint, reason = "...")]`, never `#[allow]`. The one exception is the inner `allow` of `clippy::disallowed_methods` for test code that BASE-5 describes, which `allow_attributes` does not report because it reports only outer attributes. | `allow_attributes`, `allow_attributes_without_reason` |
| BASE-3 | `security` | Write no `unsafe` code unless the map's `unsafe` decision names the module and its invariant. | `unsafe_code` |
| BASE-4 | `errors` | Code outside tests never panics on any input, so a panic that remains marks a broken invariant. An index or slice whose bound is proven carries `#[expect(clippy::indexing_slicing, reason = "...")]` that states the proof. Arithmetic overflow panics in release builds too (BASE-27). Each test crate root in `tests/` starts with `//!` lines that say what it tests, followed by `#![cfg(test)]`, so Clippy treats its helpers as test code. | `unwrap_used`, `expect_used`, `panic`, `todo`, `unimplemented`, `dbg_macro`, `unreachable`, `indexing_slicing` |
| BASE-5 | `effects` | Give each effect, such as the clock, the file system, the network or the standard streams, one owning module. The owner suppresses the lint with `#[expect]`, and other code takes a value, a writer or a trait from it. Test code may call a banned method without an `#[expect]`. This lifts, in test code only, every `disallowed-methods` entry: those that [baseline/clippy/](../baseline/clippy/) lists for BASE-6, BASE-7, BASE-11, BASE-24, BASE-50, LIB-1, SVC-1, SVC-8, PROC-1, DUR-1 and DUR-2, and those that SVC-12 asks a project to add. It lifts no `disallowed-types` or `disallowed-macros` entry. A crate whose tests call one starts with `#![cfg_attr(test, allow(clippy::disallowed_methods, reason = "BASE-5: test code"))]` after its `//!` lines, and each crate root in `tests/` whose tests call one carries the same line after its `#![cfg(test)]`. A project may instead start a test module's own file, such as `src/store/tests.rs`, with `#![allow(clippy::disallowed_methods, reason = "BASE-5: test code")]`, which covers that file and the modules below it. The change that adds a crate's first test that calls a banned method adds the line. Production code keeps the ban, because `cargo clippy --all-targets` also checks each library and binary without `cfg(test)`; `cargo clippy --tests` alone does not check every one of them. A test-support crate, whose only users are other crates' tests, and code behind a `testing` feature are built without `cfg(test)`, so they keep their `#[expect]`s. A print macro needs `#[expect(clippy::disallowed_macros)]`, and in the owner also `#[expect(clippy::print_stdout)]` or `#[expect(clippy::print_stderr)]`. The clock's owner is the `crumbkit_clock` crate, so production code reads the time through its functions or its `Clock` trait, and a project keeps no module of its own that reads the clock. | `disallowed_methods`, `disallowed_types`, `disallowed_macros`, [baseline/clippy/](../baseline/clippy/) |
| BASE-6 | `effects` | Read the environment once, in the entry point, into a snapshot that the rest of the program takes as a value. No code sets or removes a variable of its own process, and a library reads none. | `disallowed_methods` on `std::env::*` |
| BASE-7 | `errors` | Return typed errors from production code, and never build an untyped one. Return the exit code from `main` instead of calling `std::process::exit`. | `disallowed_macros` listing the project's untyped-error macros, such as `anyhow::anyhow`; `disallowed_methods` on `std::process::exit` |
| BASE-8 | `build` | Keep visibility no wider than its use, and delete dead code. | `unreachable_pub`, `dead_code` |
| BASE-9 | `build` | A module with children is `foo.rs` beside `foo/`, never `foo/mod.rs`. | `mod_module_files` |
| BASE-10 | `size` | A function has at most 150 lines, counted by Clippy. A longer function fails the build, and is split. | `too_many_lines` |
| BASE-11 | `concurrency` | Wait for a signal the code can observe, and never sleep to let something happen. A retry's backoff sleeps through the clock owner's pause (BASE-5) in synchronous code, and through the project's async timer owner in async code, because the pause blocks its thread (SVC-8). When the source has no event to wait on, such as a file another process writes without notice, poll it at an interval paced the same way, and say at the poll that the source has no event. A timed wait on a real event, such as a condvar, `poll(2)` or a socket read, meets this rule without the clock owner, and may recheck the project's own cancellation flag when it times out. A source the project owns, such as its own thread, channel or lock, always gets an event: a message when the thread finishes, one channel carrying an enum in place of several channels, or a condvar in place of polling a lock. Every poll interval and wait timeout is a named constant or a validated configuration value. | `disallowed_methods` on `std::thread::sleep`, `tokio::time::sleep` in production code; review in test code, which BASE-5 exempts from the lint |
| BASE-12 | `types` | A numeric conversion that can lose information returns an error or states how it rounds. Use `From` for a lossless conversion and `TryFrom` for a fallible one. A float becomes an integer only through one helper that rounds explicitly and checks the range. Keep `as` for conversions that cannot lose anything, such as reading an enum's discriminant. | `cast_possible_truncation`, `cast_sign_loss`, `cast_possible_wrap`, `cast_precision_loss`, `cast_lossless` |
| BASE-13 | `build` | Name each imported item outside tests. Do not use glob imports such as `use foo::*` or `use Enum::*`. A glob from a module named `prelude`, and a `pub use` re-export glob, are allowed. | `wildcard_imports`, `enum_glob_use` |
| BASE-14 | `build` | A function takes and returns `Option<&T>`, never `&Option<T>`. An exported function follows the rule when it is added or its signature changes. A trait implementation, or a signature another crate's contract fixes, such as a serde `serialize_with` function, follows that contract and carries an `#[expect]` where the lint fires. | `ref_option` for private functions, review for exported ones |
| BASE-15 | `build` | Write a loop with a side effect as a `for` loop, never `for_each`. | `needless_for_each` on a collection's iterator, review for other iterators |
| BASE-16 | `build` | A function takes at most three `bool` parameters. Use an enum for any further choice. | `fn_params_excessive_bools` |
| BASE-56 | `types` | A match on an enum names every variant it handles, so a new variant fails Clippy at each match whose top-level `_` or binding arm hides it, apart from the positions below that the lints do not report. `match_wildcard_for_single_variants` reports an arm that stands for exactly one variant of an enum not marked `#[non_exhaustive]`. `wildcard_enum_match_arm` reports an arm that stands for two or more variants, or for a variant of a `#[non_exhaustive]` enum. An arm that a lint reports stays only with `#[expect(lint, reason = "...")]` for that lint. An `#[expect]` for the other lint is unfulfilled and fails the build. The attribute goes on the statement that holds the match, or on the tail expression when the match is in a function's tail. When the compiler refuses the attribute there or reports it unused, bind the match with `let` and put the attribute on that `let`. Bind the whole expression instead when moving the match would change when or how often it runs, or how long a temporary in its scrutinee lives. A whole expression of type unit is bound with `let () =`. On an arm it fails the build, and on a function that holds another match it also covers that match. A match on another crate's `#[non_exhaustive]` enum names the known variants in arms that do not include `_`, and ends in a separate `_` or binding arm, which neither lint reports until the enum gains a variant. An or-pattern that joins named variants with `_`, such as `E::A \| _ =>` or `other @ (E::A \| _) =>`, is not allowed. When a named arm needs the value, write the variant without an `@` binding and use the matched variable in the arm's body, because Clippy does not count `other @ Variant` as naming the variant. When stable Rust cannot name every variant of that enum, as with `std::io::ErrorKind`, the `_` keeps an `#[expect]` for `wildcard_enum_match_arm` whose reason says so. `matches!` and `if let` that test for one variant are allowed. A tuple match or a nested pattern may use a wildcard, and it names the variants only when each one needs its own decision. A match generated by `macro_rules!`, or with a `#[cfg]` attribute on an arm, follows this rule as any other match does. Neither lint reports any of these positions, so an `#[expect]` for either lint at one of them fails the build. `Option` and `Result` are outside this rule. | `wildcard_enum_match_arm` and `match_wildcard_for_single_variants`; review for a wildcard in a tuple match or a nested pattern that hides variants which each need their own decision; review for a top-level `_` or binding arm in a match generated by `macro_rules!` or with a `#[cfg]` attribute on an arm |
| BASE-50 | `concurrency` | Take each `std::sync` lock through one owning module, so the decision about poisoning has one home. The owner recovers a poisoned lock with `PoisonError::into_inner` only when the guarded data cannot be left half-changed: the lock guards `()`, or every write is one step. A comment at the recovery says which. A lock whose data holds an invariant across several steps turns poisoning into a typed error (BASE-7), and neither recovers nor panics. | `disallowed_types` on `std::sync::Mutex` and `std::sync::RwLock`, and `disallowed_methods` on `PoisonError::into_inner`, which each lock's owning module suppresses with `#[expect]` ([baseline/clippy/base.toml](../baseline/clippy/base.toml)); review for how the owner recovers or reports a poisoned lock |

## tool

| ID | Group | Rule | Check |
| --- | --- | --- | --- |
| BASE-17 | `build` | Format all code with rustfmt. | `cargo fmt --check` |
| BASE-18 | `dependencies` | Every dependency has a licence and a source that [baseline/deny.toml](../baseline/deny.toml) allows. | `cargo deny check bans licenses sources` |
| BASE-19 | `dependencies` | Every declared dependency is used. | `cargo shear` |
| BASE-20 | `testing` | The test runner never retries a failed test. | [baseline/nextest.toml](../baseline/nextest.toml) |
| BASE-59 | `build` | The root `Cargo.toml` sets `[profile.dev] debug = "line-tables-only"` and `[profile.dev.package."*"] debug = false`, and neither `[profile.test]` nor `.cargo/config.toml` sets either key to another value. A debugger then shows files and lines but no local variables. `cargo build --config 'profile.dev.debug=true'` builds once with them. | the lane's `debug profile` step |
| BASE-60 | `build` | A commit that changes no build input rebuilds nothing. A build script declares each file and environment variable it reads with `cargo::rerun-if-changed` and `cargo::rerun-if-env-changed`, and watches only files that exist. A tool may put its commit into a release build, which a build script recognises by Cargo's `PROFILE` variable being `release`. A development or test build does not run git and does not embed the commit. | the lane's `rebuild` step |

## drift

| ID | Group | Rule | Check |
| --- | --- | --- | --- |
| BASE-21 | `size` | A production `.rs` file has at most 1,000 lines, counting every line. A file over the limit is split by responsibility, or listed as an exception in the map with a correction. Files that hold only tests, such as `foo/tests.rs` and files under `tests/` and `benches/`, have no limit. | drift |
| BASE-22 | `testing` | Put a module's unit tests in `foo/tests.rs`, declared as `#[cfg(test)] mod tests;`. Under `src/`, `#[cfg(test)]` appears only on `mod` declarations, so production code has no test-only branch. | `test-layout` in bin/drift |
| BASE-23 | `dependencies` | Every dependency entry in every `Cargo.toml` that states a version or a git source has a comment line above it that says why the project needs it. An entry such as `foo.workspace = true` needs no comment, because the workspace entry has one. | `dependency-reasons` in bin/drift |
| BASE-24 | `security` | Hold every secret in a `secrecy` type, such as `SecretString`, whose `Debug` prints a placeholder. Call `expose_secret` only in the files that the map's BASE-24 binding lists. | `disallowed_methods` on `expose_secret` and `expose_secret_mut` ([baseline/clippy/base.toml](../baseline/clippy/base.toml)), which the listed files suppress with `#[expect]`; drift for the binding; review for which values are secrets |
| BASE-25 | `build` | The pull-request lane runs the steps in [docs/lanes.md](../docs/lanes.md#pull-request-lane) within a time budget that the map's `lanes` decision states. A check that does not fit the budget, such as fuzzing, long property tests, benchmarks or a platform matrix, runs in another lane that the decision also records. | `lanes-decision` in bin/drift for the decision, review for its content |
| BASE-26 | `dependencies` | Pin every build input other than the language version, which BASE-58 pins. `Cargo.lock` is committed, and CI passes `--locked` to every Cargo command that resolves dependencies. CI installs each tool at a stated version, and pins each GitHub Action to a commit. Every package uses edition 2024. Dependabot moves these pins and the Rust release that BASE-58 pins, configured as crumbkit/standards' repo-standards REPO-2 to REPO-4 require: one grouped pull request a week per ecosystem after a 7-day cooldown, and one grouped security-update pull request per ecosystem as soon as an alert is raised. | `lockfile-edition` in bin/drift for the lockfile and the edition; review for the rest |
| BASE-27 | `build` | `[profile.release]` in the root manifest sets `overflow-checks = true` and leaves `panic` at `unwind`. A project that ships a binary records its `lto`, `codegen-units` and `strip` settings in the map's `release-profile` decision. | `release-profile` in bin/drift for `overflow-checks` and `panic`, review for the rest |
| BASE-54 | `testing` | Every property test runs with one fixed seed and without proptest's failure persistence files. The `[env]` table in `.cargo/config.toml` sets `PROPTEST_RNG_SEED` and `PROPTEST_DISABLE_FAILURE_PERSISTENCE`, and `cargo test` and `cargo nextest` pass both to every test. A fix for a failing case that a property test found adds a unit test that holds the failing input. | `proptest-seed` in bin/drift for the two settings, review for the unit test |
| BASE-58 | `language-version` | Pin the language version. `rust-toolchain.toml` names an exact Rust release, such as `1.97.1`, and CI builds with the release it names. | `toolchain` in bin/drift for the file, review for CI |

## test

| ID | Group | Rule | Check |
| --- | --- | --- | --- |
| BASE-28 | `effects` | Keep a catalog of every environment variable the program reads, with its purpose, its accepted form, and what the program does when it is absent, empty or invalid. | a test that the catalog matches the snapshot's reads (BASE-6) |

## release

| ID | Group | Rule | Check |
| --- | --- | --- | --- |
| BASE-29 | `dependencies` | Ship no dependency with a known security advisory. `cargo deny check advisories` runs daily on main and blocks every release. An ignored advisory in `deny.toml` names its ID, why it does not apply, and the date by which it is reviewed again. | `cargo deny check advisories`, scheduled and in the release lane |
| BASE-30 | `dependencies` | Build every shipped binary with `cargo auditable`, so the binary records the dependency versions it contains. | the release lane's build command |

## review

| ID | Group | Rule | Where it applies |
| --- | --- | --- | --- |
| BASE-31 | `types` | Withdrawn. BASE-42 holds its content. | none |
| BASE-32 | `types` | Withdrawn. BASE-42 holds its content. | none |
| BASE-33 | `testing` | Withdrawn. No rule replaces it. BASE-5 keeps each effect in its owning module. | none |
| BASE-34 | `concurrency` | Give every read a size limit, every retry a count and a backoff, and each operation one deadline that covers all its steps. Each attempt of an outbound call takes its timeout from what remains of that deadline. Resend only requests that are safe to resend. A call through a provider's SDK sets the SDK's timeout for the whole operation, including its retries, from what remains of the deadline. A service derives each operation's deadline from what remains of the inbound request's deadline. | `**/*.rs`, `**/*.toml`, `**/*.yaml`, `**/*.yml`, `.github/workflows/**` |
| BASE-35 | `testing` | A test that involves time starts its deadline after its fixture is ready, injects the clock when it tests a deadline or expiry, and never compares `.elapsed()` with an upper bound. A test of a timed wait on a real event (BASE-11) triggers the event or the cancellation, and tests the timeout with a short configured value. It never waits out the full real timeout, so such a wait takes its timeout as a parameter or configuration value with the named constant as its default. | `**/*.rs` |
| BASE-36 | `testing` | Withdrawn. No rule replaces it. | none |
| BASE-37 | `design` | Withdrawn. No rule replaces it. | none |
| BASE-38 | `design` | Withdrawn. No rule replaces it. | none |
| BASE-39 | `design` | Withdrawn. No rule replaces it. | none |
| BASE-40 | `build` | Withdrawn. No rule replaces it. | none |
| BASE-41 | `design` | Withdrawn. No rule replaces it. | none |
| BASE-42 | `types` | Give each domain meaning one type with one validation rule, and prefer a standard or library type to a new one. Parse input into its type once, where it enters the program. Every function inside the program takes that type, and the raw value appears only where the value leaves the program, such as in a request, a file or a message. The type keeps its fields private, and every way to build it, including `Deserialize`, goes through one checking constructor, for example with `#[serde(try_from = "String")]`. Use `TryFrom` or `FromStr` for a value from one input, and a named constructor such as `Range::new(start, end)` for a value built from several. Do not implement `Deref` to the raw value. A function that takes the raw value must check it again, and a missing check is a defect. | `**/*.rs` |
| BASE-43 | `types` | Withdrawn. BASE-57 holds the rule for state machines. | none |
| BASE-44 | `errors` | Make each outcome the domain expects, such as a refusal or an empty result, a variant of the operation's outcome enum, carrying what explains it. Keep `Result::Err` for technical failures outside the domain's outcomes, such as an unreachable service or a malformed answer. A checking constructor's refusal (BASE-42) is its `Err`, and the operation that receives the raw value turns it into a variant when the domain expects invalid input. Do not use a general two-way type such as `Either` in place of the outcome enum. | `**/*.rs` |
| BASE-45 | `types` | A type admits only the states the code handles. Where `bool` and `Option` fields can combine into a state the code cannot handle, such as two `Option`s of which exactly one is set, or where a `String` holds one of a few known values, use an enum with one variant per state that holds that state's data. | `**/*.rs` |
| BASE-46 | `types` | Withdrawn. No rule replaces it. BASE-4's lints catch a parse that can panic. | none |
| BASE-47 | `errors` | Withdrawn. No rule replaces it. | none |
| BASE-48 | `dependencies` | Withdrawn. No rule replaces it. | none |
| BASE-49 | `design` | Withdrawn. No rule replaces it. | none |
| BASE-51 | `effects` | Withdrawn. BASE-5 gives the network one owning module, and BASE-34 holds the deadline of each outbound call and the rule that only requests safe to resend are resent. | none |
| BASE-52 | `design` | Withdrawn. No rule replaces it. | none |
| BASE-53 | `testing` | Withdrawn. No rule replaces it. | none |
| BASE-55 | `size` | Withdrawn. [docs/rules.md](../docs/rules.md#writing-a-limit) holds its content as advice for writing a limit. | none |
| BASE-57 | `types` | This rule covers a value that moves between named states through defined events, whose current state is known only at run time, and that has three or more states or data that differs by state. A plain data or configuration field that may hold any value at any time is outside this rule. A covered value holds its states in one enum, with each state's data in its variant (BASE-45). A transition is a method on the owning type that takes the current state, or `self`, and returns the next state or an enum of the states it can reach. The method computes the next state from values and performs no effect; the caller performs each effect and passes its result to the next transition. No code outside the owning module assigns the state field or constructs a state variant, and the module exposes the transitions. A match on the enum follows BASE-56. The owning module's doc comment holds a state table that names each state, event and next state, and a test covers each row. The table also names the crash points between states when the state outlives the process or spans an external effect. | `**/*.rs` |

## Reasons

- BASE-1: The baseline turns on pedantic lints one at a time. The `pedantic`
  group gains lints with every Clippy release, so enabling the whole group
  would fail builds on a toolchain update.
- BASE-2: An `#[expect]` warns when its lint stops firing, so a stale
  suppression is found and removed.
- BASE-4: Overflow checks in release builds (BASE-27) turn a silent wrap into
  a panic at the place where the invariant broke.
- BASE-5: Clippy's `disallowed-methods` entries have no setting that exempts
  tests, so the exemption is a lint attribute. It is `allow` and not
  `expect`, because a crate-level `expect` fails the build in a feature
  combination or on a platform where no test calls a banned method. An
  `#[expect]` left on test code still passes, because an inner level
  overrides the crate's.
- BASE-11: A sleep that waits for something to happen is either too long,
  which makes the program slow, or too short, which makes it flaky. The clock
  owner's pause cannot be interrupted, so a timed wait on a real event that
  went through it would react late to the event and to cancellation.
- BASE-12: An `as` cast truncates, wraps or rounds silently, so an
  out-of-range length or price becomes a wrong value instead of an error.
  `as_conversions` is not enabled, because it also flags lossless casts.
- BASE-13 to BASE-16 and BASE-50 draw on Google's Rust style guide
  (<https://google.github.io/styleguide/rustguide.html>). BASE-50 relaxes the
  guide's rule never to take data out of a poisoned mutex.
- BASE-13: A glob import hides where a name comes from, and a name added
  upstream can collide with a local one when a dependency updates.
- BASE-14: A caller that holds only a `&T` cannot pass it as `&Option<T>`
  without cloning it into an `Option<T>`.
- BASE-15: Inside `for_each`, `break` and `?` are unavailable, and `return`
  ends only the current item.
- BASE-16: A call such as `run(true, false, true)` does not say what each
  argument means, and swapped arguments still compile.
- BASE-20: A retry turns a flaky test into a passing one and hides it.
- BASE-59: On crumbkit/flare and crumbkit/crumbkit, these settings made the
  test build 34% and 22% faster, and target/ after a full build 73% and 66%
  smaller, in 9 paired runs each on GitHub's Linux runners. A panic still
  names its file and line, and a backtrace keeps file and line for the
  project's own frames. A dependency's frames keep only their function names.
  `debug-assertions` and `overflow-checks` are separate keys, so tests check
  the same things. The `test` profile inherits `dev`, so tests build with
  the same settings.
- BASE-60: Cargo reruns a build script whose watched file is missing on every
  build, and reruns a script that watches the commit after every commit. A
  rerun rebuilds the crate and everything that depends on it, after each
  commit, rebase and branch switch. Cargo sets `PROFILE` to `release` for
  `release` and for a custom profile that inherits it, and to `debug` for
  `dev`, `test` and the profiles that inherit them. When the rule was
  written, three of eight crumbkit repositories rebuilt after an empty
  commit: two embedded the commit in every build, and one watched a file that
  only its UI build creates.
- BASE-21: Long files mix responsibilities and are too large for a person
  or an agent to read whole.
- BASE-22: A test-only constructor under `#[cfg(test)]` is a second way to
  build a type, which BASE-42 forbids.
- BASE-26 and BASE-58: An unpinned toolchain or tool changes the build when
  a new version is released, and a pull request then fails for a change it
  did not make. The language version is a rule of its own, so a report shows
  its result apart from the result of the other pins.
- BASE-27: Without overflow checks a release build wraps silently while the
  debug build that tests use panics, so the two behave differently.
  `panic = "abort"` would skip destructors and stop other requests from
  unwinding cleanly.
- BASE-29: An advisory can be published after a dependency is locked, so a
  check on pull requests alone misses advisories against code already on
  main.
- BASE-30: Scanners such as `cargo audit bin` read the recorded dependency
  list, so a later advisory can be matched against binaries already shipped.
- BASE-34: A per-attempt timeout can outlast the caller's whole deadline,
  attempts in series add up, and an immediate retry can repeat a request
  whose action is not idempotent.
- BASE-35: A test that compares elapsed time with an upper bound fails under
  load. The `elapsed-bound` step of bin/drift checks only the `.elapsed()`
  clause, and a reviewer checks the other clauses.
- BASE-42, BASE-44 and BASE-57 follow the experience report "Functional
  State Machines in Rust: Typestate and Newtype Patterns"
  (doi:10.1145/3830438.3830958). In that report a newtype that was built once
  and taken everywhere removed invalid states cheaply, and a function that
  took the raw value lost the guarantee. The report recommends effect-free
  transitions, named outcome variants over a generic `Either`, and `TryFrom`
  for construction. It also suggests `Deref` to ease adoption, which BASE-42
  rejects because `Deref` lets raw-value signatures accept the type without a
  check.
- BASE-45 follows Yaron Minsky's principle "make illegal states
  unrepresentable" ("Effective ML Revisited", 2011). The compiler checks that
  a `match` on an enum handles every variant, and nothing checks a field
  combination.
- BASE-50: BASE-27 keeps `panic = "unwind"`, so a thread that panics while
  it holds a `std::sync` lock poisons the lock for the other threads. A write
  that the panic interrupted can leave the data broken. `tokio::sync` locks
  do not poison.
- BASE-54: A random seed lets a pull request fail on a case that its change
  did not cause, and a passing run says nothing about the next one.
  Persistence files are written where the test ran and are not committed, so
  a failing case found in CI is lost. The unit test keeps the case in the
  repository, where every run checks it.
- BASE-56: A `_` arm still compiles when the enum gains a variant, so the new
  variant takes the default branch with no warning. In starmap, matches on
  `Form` ended in `_ => "another type"`, and the new `Form::SocketAddress`
  took that branch until 63c51fb named it. In another project, a match ending
  in `_ => "utf8"` labels any encoding added later as UTF-8. Clippy reports
  an arm that stands for exactly one variant of an enum not marked
  `#[non_exhaustive]` under `match_wildcard_for_single_variants`, and
  `wildcard_enum_match_arm` does not report that arm, so the baseline denies
  both lints. When that enum gains a variant, the arm stands for two and
  `wildcard_enum_match_arm` reports it instead. An `#[expect]` that names
  `match_wildcard_for_single_variants` for that match is then unfulfilled.
  On another crate's `#[non_exhaustive]` enum, `wildcard_enum_match_arm`
  suggests `E::C | _` for a `_` arm that hides the variant `E::C`. Clippy
  reports an arm only when its whole pattern is `_` or a bare binding, so it
  never reports that or-pattern, and the next variant takes it with no
  error. A project had adopted the one-arm form in 33 arms before this was
  found.
- BASE-57: State held in `bool` and `Option` fields lets each writer make its
  own transition, so no single place says which moves are legal. No Clippy
  lint identifies a field by its role, so a reviewer checks this rule until a
  tool can find assignments to a state field.
