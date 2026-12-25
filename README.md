# rust-standards

These are the rules that Luke Randall's open-source Rust projects follow.
They are opinionated on purpose. Each rule says what to do, gives a reason
when the reason is not obvious, and names the cheapest check that enforces
it.

The rules are a draft. Nothing here is versioned or tagged yet.

## Index

```text
README.md                      what the standards are, this index and the profiles
docs/
├── builds.md                  guidance for faster builds, with how to measure each setting
├── lanes.md                   the pull-request lane, and the scheduled and release checks
└── rules.md                   check tiers, concern groups, version pins, where a rule applies, versions, writing a limit
.github/workflows/
├── rust-lane.yml              the shared pull-request lane that every project calls
└── self-test.yml              runs rust-lane.yml on tests/fixture and, on pull requests, on tests/faults, checks each rule's group, runs the tests and uploads its compliance report
AGENTS.md                      rules for editing this repository
adoption.md                    the rust-standards.toml format
profiles/
├── base.md                    BASE-*  every project
├── cli.md                     CLI-*   programs that people or agents run from a shell; CLI-16 adopts crumbkit's standard
├── library.md                 LIB-*   crates that other crates depend on
├── service.md                 SVC-*   network services
├── child-process.md           PROC-*  projects that start other programs
├── durable-state.md           DUR-*   files that must survive a crash or an upgrade
└── pins.toml                  where a project pins its language version (BASE-58), which trew reads
bin/
├── drift                      the drift check, which compares a project's files with the drift rules and its map
└── pins                       checks profiles/pins.toml, and judges its pins against a project with --project
pyproject.toml                 the Python checks of bin/drift and bin/pins, which follow crumbkit/python-standards (python-standards.toml)
scripts/
└── compliance-results.sh      turns self-test.yml's job results into the results file of standards.toml's suite gates
baseline/
├── lints/base.toml            [workspace.lints] for every project
├── lints/library.toml         lints that the library profile adds
├── clippy/base.toml           clippy.toml entries for every project
├── clippy/<profile>.toml      clippy.toml entries that a profile adds
├── deny.toml                  cargo-deny configuration
└── nextest.toml               .config/nextest.toml
templates/
├── ci.yml                     a GitHub Actions workflow that calls the shared lane and runs the advisory check
├── dependabot.yml             weekly updates of every pin except the lane's commit, which moves by hand with standards.commit, and grouped security updates (BASE-26, BASE-58, REPO-2 to REPO-4)
└── rust-toolchain.toml        an exact toolchain pin (BASE-58)
examples/
└── notekeeper.toml            a worked adoption map for a small CLI
tests/
├── fixture/                   a crate that meets the baseline, for the self-test
├── faults/                    copies of the fixture with one fault each, on which the self-test expects the lane to fail
├── own-pins/                  projects that this repository's pins are judged against
├── pins/                      pins.toml fixtures for tests/pins.sh
├── pins.sh                    tests bin/pins and checks profiles/pins.toml
├── drift/good/                a project that passes every step of bin/drift, which tests/drift.sh changes for each case
├── drift.sh                   tests bin/drift
├── test_drift_python.py       checks that bin/drift parses as Python 3.12, which the lane runs it with
├── compliance-results.sh      tests scripts/compliance-results.sh
├── test_python_files.py       checks that pyproject.toml names every Python script
├── test_fixture.py            checks that the fixture holds every baseline lint and clippy.toml entry
└── pins.expected              the pins this repository's pins.toml names
```

## Profiles

- A project adopts `base` and every other profile that describes it.
- A project ignores the rules of a profile it does not adopt.
- A project's `clippy.toml` is the union of the fragments of the profiles it
  adopts.
- A project may use a baseline file from a profile it does not adopt, such
  as `lints/library.toml`. Using the file adopts none of that profile's rules.
- A project that adopts `cli` also adopts crumbkit's standard for the
  crumbkit crates that crumbkit's KIT-7 counts (CLI-16). crumbkit's standard
  holds the rules that come with its crates, such as `crumbkit::parse` and
  failure codes, and ships with each crumbkit release from 0.6.5. CLI-16
  asks for crumbkit 0.6.16 or later, the first release whose standard holds
  the usage-log rules.

