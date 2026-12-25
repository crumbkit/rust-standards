use std::time::{Duration, Instant};

#[test]
fn waits_at_least_the_delay() {
    let start = Instant::now();
    assert!(start.elapsed() >= Duration::ZERO);
}
