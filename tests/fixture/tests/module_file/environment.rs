#![allow(clippy::disallowed_methods, reason = "BASE-5: test code")]

#[test]
fn reads_the_working_directory_in_a_test() {
    assert!(std::env::current_dir().is_ok());
}
