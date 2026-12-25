//! LIB-8's `thread_local!` case. Clippy reports `thread_local!` at the crate
//! root, so no `#[expect]` on a function or a module reaches it. This crate
//! root holds nothing else, so its `#![expect]` hides no other macro.
#![cfg(test)]
#![expect(
    clippy::disallowed_macros,
    reason = "LIB-8: the fixture's case of a thread-local value"
)]

use std::cell::Cell;

std::thread_local! {
    static CALLS: Cell<u32> = const { Cell::new(0) };
}

#[test]
fn counts_the_calls_on_one_thread() {
    CALLS.with(|calls| calls.set(calls.get().saturating_add(1)));
    assert_eq!(CALLS.with(Cell::get), 1);
}
