# library

A project adopts this profile when other crates depend on it.

## lint

| ID | Group | Rule | Check |
| --- | --- | --- | --- |
| LIB-1 | `effects` | The library reads no environment variable and writes to no standard stream. It takes writers and values from its caller. It reads the time through the clock owner (BASE-5), and takes a `crumbkit_clock::Clock`, such as an `impl Clock`, from its caller when its tests need to control the time. A call to a `crumbkit_clock` function, such as `crumbkit_clock::now`, does not break this rule. | [baseline/clippy/base.toml](../baseline/clippy/base.toml), `print_stdout`, `print_stderr`; review for a library whose tests need to control the time and that takes no `Clock` |
| LIB-2 | `interface` | Every public item has a doc comment. A public function's doc comment says when it returns an error and when it panics, and every intra-doc link resolves. | `missing_docs`, `missing_errors_doc` and `missing_panics_doc` in [baseline/lints/library.toml](../baseline/lints/library.toml); `RUSTDOCFLAGS="-D warnings" cargo doc --workspace --no-deps`, because only rustdoc runs the link lint |
| LIB-3 | `interface` | Mark a public function `#[must_use]` when its only effect is its return value. | `must_use_candidate` |
| LIB-8 | `effects` | The library keeps no global state. | `disallowed_macros` on `thread_local!` and `disallowed_types` on the `std::sync::atomic` types ([baseline/clippy/library.toml](../baseline/clippy/library.toml)); BASE-3's `unsafe_code` refuses `static mut`, and BASE-50's entries catch a `std::sync` lock; review for a `LazyLock` or `OnceLock` that holds changing state, a `tokio` or `parking_lot` lock, and a lock in a module that suppresses BASE-50's entry |
| LIB-9 | `interface` | Mark a public struct or enum `#[non_exhaustive]` from its first release when it may gain a field or a variant, and give such a struct a constructor or a builder. Leave an enum unmarked when the domain fixes its cases, such as a compass direction. | `exhaustive_structs` and `exhaustive_enums` in [baseline/lints/library.toml](../baseline/lints/library.toml), which a type whose domain fixes its cases suppresses with `#[expect]`; review for whether a type may grow, and for the constructor or builder of a marked struct |

## tool

| ID | Group | Rule | Check |
| --- | --- | --- | --- |
| LIB-4 | `language-version` | `rust-version` in `Cargo.toml` states the minimum supported Rust version, and every target builds on it with every feature. | `cargo +<rust-version> check --workspace --all-targets --all-features` |
| LIB-5 | `build` | The library builds without warnings with no features, with each feature alone and with all features. | `CARGO_BUILD_WARNINGS=deny cargo hack clippy --locked --workspace --each-feature --all-targets` |

## drift

| ID | Group | Rule | Check |
| --- | --- | --- | --- |
| LIB-6 | `interface` | No feature is on by default, and each feature has a comment line that says what it adds. | `feature-table` in bin/drift |

## release

| ID | Group | Rule | Check |
| --- | --- | --- | --- |
| LIB-7 | `interface` | A release's version follows semantic versioning for the public API, and the changelog lists each API change. | `cargo semver-checks` |

## Reasons

- LIB-5: `--all-features` hides a feature that does not build alone, because
  another feature supplies an import or an item that it needs.
- LIB-6: A default feature is on for every dependant that does not opt out,
  so it adds build time and crates that most callers never use.
- LIB-9: Adding a field or a variant to an exhaustive public type breaks
  every dependant that builds or matches it, so the change needs a major
  version.
