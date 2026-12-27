use super::checked_add;

#[test]
fn adds_two_numbers() {
    assert_eq!(checked_add(2, 3), Some(5));
}

#[test]
fn reports_overflow() {
    assert_eq!(checked_add(u32::MAX, 1), None);
}

#[cfg(feature = "double")]
#[test]
fn doubles_a_number() {
    assert_eq!(super::double(4), Some(8));
}

// BASE-5: test code calls a method that disallowed_methods bans, with no
// `#[expect]`, because the crate root allows the lint under `cfg(test)`.
#[test]
fn reads_the_environment_in_a_test() {
    assert!(std::env::var_os("PATH").is_some());
}
