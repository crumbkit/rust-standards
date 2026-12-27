//! BASE-5's second place: this crate root has no line that allows
//! disallowed_methods, and the test module's own file carries it. The crate
//! root is main.rs in its own folder, so `mod environment;` finds the file
//! beside it.
#![cfg(test)]

mod environment;
