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
