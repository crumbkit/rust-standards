#![allow(clippy::disallowed_methods, reason = "BASE-2: test code")]

#[test]
fn reads_an_env_var_in_a_submodule_test() {
    let _ = std::env::var_os("PATH");
}
