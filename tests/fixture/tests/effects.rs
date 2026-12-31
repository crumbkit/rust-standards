//! Each file in `tests/` is its own crate root, so it carries the test-code
//! `allow(clippy::disallowed_methods)` attribute when a test calls a disallowed
//! method such as `std::env::var_os` (BASE-2, LIB-1).
#![cfg(test)]
#![cfg_attr(test, allow(clippy::disallowed_methods, reason = "BASE-2: test code"))]

#[test]
fn reads_an_env_var_in_a_test() {
    let _ = std::env::var_os("PATH");
}
