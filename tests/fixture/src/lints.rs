//! One case for each lint entry that names a path of `std::sync`,
//! `secrecy`, `tokio` or `log`, one case that stands for the twelve atomic
//! types of the library profile, and one case each for its
//! `exhaustive_structs` and `exhaustive_enums`. Each case carries the
//! `#[expect]` that its rule asks of the owning module. The lane fails when
//! an `#[expect]` is removed, because the lint denies the case, and when the
//! lint stops firing, because an unfulfilled expectation is a warning. The
//! `thread_local!` case is tests/thread_local.rs, because Clippy reports that
//! macro at the crate root.

use secrecy::{ExposeSecret, ExposeSecretMut, SecretString};

/// Returns the length of a secret's value (BASE-24).
#[must_use]
#[expect(
    clippy::disallowed_methods,
    reason = "BASE-24: the fixture's one reader of a secret"
)]
pub fn secret_length(secret: &SecretString) -> usize {
    secret.expose_secret().len()
}

/// Lowercases a secret's value in place (BASE-24).
#[expect(
    clippy::disallowed_methods,
    reason = "BASE-24: the fixture's one writer of a secret"
)]
pub fn lowercase_secret(secret: &mut SecretString) {
    secret.expose_secret_mut().make_ascii_lowercase();
}

/// Adds the values one at a time under a `Mutex`, and returns `None` when
/// the sum overflows or the lock is poisoned (BASE-50).
#[must_use]
#[expect(
    clippy::disallowed_types,
    reason = "BASE-50: the fixture's owner of a Mutex"
)]
pub fn locked_sum(values: &[u32]) -> Option<u32> {
    let total = std::sync::Mutex::new(0_u32);
    for value in values {
        let mut guard = total.lock().ok()?;
        *guard = guard.checked_add(*value)?;
    }
    total.into_inner().ok()
}

/// Reads a value through an `RwLock`, and returns `None` when the lock is
/// poisoned (BASE-50).
#[must_use]
#[expect(
    clippy::disallowed_types,
    reason = "BASE-50: the fixture's owner of an RwLock"
)]
pub fn locked_read(value: u32) -> Option<u32> {
    let lock = std::sync::RwLock::new(value);
    lock.read().ok().map(|guard| *guard)
}

/// Takes the value out of a poison error (BASE-50).
#[must_use]
#[expect(
    clippy::disallowed_methods,
    reason = "BASE-50: the guarded value is written in one step"
)]
pub fn recover(value: u32) -> u32 {
    std::sync::PoisonError::new(value).into_inner()
}

/// Sends a value through an unbounded standard channel (SVC-8).
#[must_use]
#[expect(
    clippy::disallowed_methods,
    reason = "SVC-8: the fixture's case of an unbounded channel"
)]
pub fn std_channel(value: u32) -> Option<u32> {
    let (sender, receiver) = std::sync::mpsc::channel();
    sender.send(value).ok()?;
    receiver.recv().ok()
}

/// Sends a value through an unbounded tokio channel (SVC-8).
#[must_use]
#[expect(
    clippy::disallowed_methods,
    reason = "SVC-8: the fixture's case of an unbounded channel"
)]
pub fn tokio_channel(value: u32) -> Option<u32> {
    let (sender, mut receiver) = tokio::sync::mpsc::unbounded_channel();
    sender.send(value).ok()?;
    receiver.try_recv().ok()
}

/// Logs a value with `log::trace!` (SVC-9).
#[expect(
    clippy::disallowed_macros,
    reason = "SVC-9: the fixture's case of log::trace"
)]
pub fn log_trace(value: u32) {
    log::trace!("value {value}");
}

/// Logs a value with `log::debug!` (SVC-9).
#[expect(
    clippy::disallowed_macros,
    reason = "SVC-9: the fixture's case of log::debug"
)]
pub fn log_debug(value: u32) {
    log::debug!("value {value}");
}

/// Logs a value with `log::info!` (SVC-9).
#[expect(
    clippy::disallowed_macros,
    reason = "SVC-9: the fixture's case of log::info"
)]
pub fn log_info(value: u32) {
    log::info!("value {value}");
}

/// Logs a value with `log::warn!` (SVC-9).
#[expect(
    clippy::disallowed_macros,
    reason = "SVC-9: the fixture's case of log::warn"
)]
pub fn log_warn(value: u32) {
    log::warn!("value {value}");
}

/// Logs a value with `log::error!` (SVC-9).
#[expect(
    clippy::disallowed_macros,
    reason = "SVC-9: the fixture's case of log::error"
)]
pub fn log_error(value: u32) {
    log::error!("value {value}");
}

/// Logs a value with `log::log!` (SVC-9).
#[expect(
    clippy::disallowed_macros,
    reason = "SVC-9: the fixture's case of log::log"
)]
pub fn log_at_level(value: u32) {
    log::log!(log::Level::Info, "value {value}");
}

#[expect(
    clippy::disallowed_types,
    reason = "LIB-8: the fixture's case of a global atomic"
)]
static CALLS: std::sync::atomic::AtomicU32 = std::sync::atomic::AtomicU32::new(0);

/// Counts the calls in a global counter, and returns the count before this
/// call (LIB-8).
#[must_use]
pub fn count_call() -> u32 {
    CALLS.fetch_add(1, std::sync::atomic::Ordering::Relaxed)
}

/// Two numbers, a shape that never gains a field (LIB-9).
#[expect(
    clippy::exhaustive_structs,
    reason = "LIB-9: a pair has exactly two parts"
)]
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Pair {
    /// The first number.
    pub left: u32,
    /// The second number.
    pub right: u32,
}

/// A direction along a line, whose two cases the domain fixes (LIB-9).
#[expect(clippy::exhaustive_enums, reason = "LIB-9: a line has two directions")]
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Direction {
    /// Towards larger numbers.
    Up,
    /// Towards smaller numbers.
    Down,
}
