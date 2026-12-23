# cli

A project adopts this profile when it builds a program that people or agents
run from a shell.

Every such program is built on clap and
[crumbkit](https://github.com/crumbkit/crumbkit). crumbkit holds the
command-line conventions: one command grammar, failures with stable codes and
a next step, `--json` documents with JSON Schemas, listings that page, a help
guide that reveals one level at a time, a local usage log, and tests that
check all of these. crumbkit publishes the rules that come with each of its
crates as its own standard, which ships with each crumbkit release, and
CLI-16 adopts that standard. The other rules below add only what crumbkit's
standard does not cover.

| Crate | What a program uses it for |
| --- | --- |
| `crumbkit` | `parse` and `finish`, `Output` and its view flags, `Document`, `Listing` and `Page`, `Failure`, `Code` and `Recovery`, `Tool`, with its `Help` and `Leaf` records, effects, `--dry-run` and confirmation, and, through the `complete` feature, shell completion and `completion install`, `check` and `print` |
| `crumbkit-derive` | `#[derive(Failure)]`, through crumbkit's `derive` feature |
| `crumbkit-test` | the convention checks, called from ordinary `#[test]` functions |
| `crumbkit-usage` | the local usage log and the `self usage` command |
| `crumbkit-aliases` | aliases that a person defines for commands |
| `crumbkit-skills` | the embedded agent skill and `skills install`, `check` and `print` |
| `crumbkit-child` | a command that hands the terminal to another program |
| `crumbkit-markdown` | the Markdown command reference, usually through `cargo crumbkit docs` |
| `cargo-crumbkit` | `cargo crumbkit weigh` and `cargo crumbkit docs` |

## lint

| ID | Group | Rule | Check |
| --- | --- | --- | --- |
| CLI-1 | `effects` | One output module owns standard input, output and error, and reaches them through crumbkit's `Output`. Results go to standard output and diagnostics to standard error. | `print_stdout`, `print_stderr`, [baseline/clippy/base.toml](../baseline/clippy/base.toml) |

## tool

| ID | Group | Rule | Check |
| --- | --- | --- | --- |
| CLI-16 | `dependencies` | The program adopts crumbkit's standard. `crumbkit-standards.toml` at the project's root is a `crumbkit/adoption/v1` map whose `profiles` name the crumbkit crates that crumbkit's KIT-7 counts, read at the crumbkit release tag that the map's `standards.commit` names, as crumbkit's [docs/standards/adoption.md](https://github.com/crumbkit/crumbkit/blob/main/docs/standards/adoption.md) describes. The project meets each rule of those profiles or records an exception for it in that map. crumbkit publishes its standard from 0.6.5, and its usage-log rules, KIT-8, KIT-USE-1 and KIT-USE-2, from 0.6.16, so a program on an older crumbkit takes 0.6.16 or later, or records an exception for CLI-16 in its `rust-standards.toml`. | `trew validate`, with the map adopted through `[[adopt]]` in `standards.toml`; KIT-7's comparison of the map's `profiles` with `cargo metadata` |

## test

| ID | Group | Rule | Check |
| --- | --- | --- | --- |
| CLI-2 | `interface` | Withdrawn. crumbkit's standard holds this rule as KIT-2 of its `crumbkit` profile, and CLI-16 adopts it. | none |
| CLI-3 | `errors` | Withdrawn. crumbkit's standard holds this rule as KIT-3 of its `crumbkit` profile, and CLI-16 adopts it. | none |
| CLI-4 | `interface` | Withdrawn. crumbkit's standard holds this rule as KIT-4 of its `crumbkit` profile, and CLI-16 adopts it. | none |
| CLI-5 | `interface` | Withdrawn. crumbkit's standard holds this rule as KIT-5 of its `crumbkit` profile, and CLI-16 adopts it. | none |
| CLI-6 | `testing` | Withdrawn. crumbkit's standard holds this rule as KIT-6 of its `crumbkit` profile, and CLI-16 adopts it. | none |
| CLI-7 | `interface` | Withdrawn. crumbkit's standard holds this rule as KIT-8 of its `crumbkit` profile and KIT-USE-1 and KIT-USE-2 of its `crumbkit-usage` profile from crumbkit 0.6.16, and CLI-16 adopts them. | none |
| CLI-8 | `interface` | When standard output closes, such as under `head`, the program stops without a panic or an error message. Ctrl-C stops the program, removes any file it was partway through writing, and exits with code 130. | a test for each case |
| CLI-11 | `interface` | Output is the same at a terminal and in a pipe. The exceptions are the ones that crumbkit's [OUTPUT-1](https://github.com/crumbkit/crumbkit/blob/main/docs/standards/README.md) lists, such as colour, progress, prompts and the width of a text table. | a test that runs each example at a pseudo-terminal and in a pipe and compares the bytes |
| CLI-12 | `interface` | Every prompt has a flag that answers it, such as `--yes`. Without a terminal on standard input, or with `--no-input`, a command that would prompt fails with a code that names the flag. | `check_effects`, and a test that runs each prompting command without a terminal |
| CLI-13 | `errors` | Each exit code other than 0 is declared in the program's `Tool`, through its `Failures` record, with the failures that produce it, so `help exit-codes` documents it. | `check_exit_codes`, which crumbkit's KIT-6 also requires |
| CLI-14 | `interface` | The program prints no colour when `NO_COLOR` is set to a non-empty value. | a test that runs a command that prints colour at a pseudo-terminal with `NO_COLOR=1` and finds no escape codes |
| CLI-15 | `interface` | Every binary that people or agents run ships shell completion and an agent skill, and commands that install and check both. `completion install` writes the completion script into the directory where the shell loads completions and edits no startup file, such as `~/.zshrc`. `skills install` writes the program's `SKILL.md`, embedded in the binary and so matched to its version, into each agent skills directory that exists. `completion check` and `skills check` exit with a code other than 0 when an installed copy is missing or differs from what the binary would write. | a test that installs both into a temporary home directory, runs both checks and expects them to pass, then changes each installed file and expects each check to fail, and finds no file outside the completion and skill directories changed |

## review

| ID | Group | Rule | Where it applies |
| --- | --- | --- | --- |
| CLI-9 | `interface` | A command or flag has one spelling. A removed name stays as a hidden alias, or fails with a code that names its replacement. Help, the command reference and any agent skill change in the same pull request as the command. | `**` |
| CLI-10 | `security` | A secret is never a command-line argument. The program reads it from the environment, a file or a prompt. | `**/*.rs`, `**/*.sh`, `bin/**`, `scripts/**`, `**/Makefile`, `**/*.mk`, `**/[Jj]ustfile`, `**/.justfile`, `.github/workflows/**`, `**/Dockerfile*`, `**/*.md` |

## Reasons

- CLI-8: A shell reports 130 for a program that Ctrl-C stopped, and scripts
  test for it. Rust ignores SIGPIPE, so a write to a closed pipe returns an
  error that `println!` turns into a panic.
- CLI-10: Other processes on the machine can read a process's arguments.
- CLI-11: A script or an agent reads the output through a pipe, so it must
  see what a person sees at a terminal. A golden file recorded in a pipe
  then also holds at a terminal.
- CLI-12: A prompt with no flag blocks a script or an agent, which has no
  terminal to answer it.
- CLI-15: An agent learns a program from its skill, so a skill older than
  the binary teaches commands that fail. A check that fails on a stale copy
  tells the person to run the install command again after an upgrade. A
  completion install that edits a startup file can break the shell's start,
  and a directory that the shell already reads needs no edit.
  [mxv](https://github.com/crumbkit/multiverse/tree/main/crates/mxv)
  mounts both groups and is a working example.
- CLI-16: crumbkit's rules change with crumbkit's crates, and each crumbkit
  release tag holds the profiles of that release. A project that takes a
  crumbkit release takes its rules in the same change. CLI-2 to CLI-7 held
  copies of crumbkit's rules here, where a crumbkit release could not
  update them. The minimum is 0.6.16 because that release is the first
  whose standard holds the usage-log rules that replaced CLI-7, so a program
  on an older crumbkit would have no usage-log rule.
