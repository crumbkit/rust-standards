//! BASE-5's case for a file in `tests/`: each one is its own crate root, so
//! it needs its own line that allows disallowed_methods before a test in it
//! reads the clock without an `#[expect]`.
#![cfg(test)]
#![cfg_attr(test, allow(clippy::disallowed_methods, reason = "BASE-5: test code"))]

#[test]
fn reads_the_clock_in_a_test() {
    let start = std::time::Instant::now();
    assert!(std::time::Instant::now() >= start);
}
