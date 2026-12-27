//! The fixture with one fault: production code reads the environment with
//! no `#[expect]`. The crate root allows disallowed_methods only under
//! `cfg(test)`, so the lane's `clippy` step must still refuse the call in
//! the normal library target (BASE-5). The manifests and src/lints.rs link
//! to the fixture's, so this file is the copy's only fault.
#![cfg_attr(test, allow(clippy::disallowed_methods, reason = "BASE-5: test code"))]

pub mod lints;

/// Says whether the environment sets `PATH`.
#[must_use]
pub fn has_path() -> bool {
    std::env::var_os("PATH").is_some()
}
