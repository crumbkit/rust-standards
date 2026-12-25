//! A made-up library.

use std::time::{Duration, Instant};

/// Reports whether a start lies less than a limit ago.
#[tracing::instrument(skip_all, fields(limit = ?limit))]
pub fn recent(start: Instant, limit: Duration) -> bool {
    start.elapsed() < limit
}

#[cfg(test)]
mod tests;
