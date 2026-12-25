//! Embeds the checkout's commit in every build, which BASE-60 forbids outside
//! a release build. The self-test runs the lane here and expects its
//! `rebuild` step to fail: the empty commit changes the commit this script
//! watches, so Cargo reruns it and rebuilds the crate. Every other step
//! passes, because the rest of this copy is the fixture.

use std::process::Command;

fn main() {
    let commit = git(&["rev-parse", "HEAD"]).unwrap_or_default();
    tell_cargo(&format!("cargo::rustc-env=FIXTURE_COMMIT={commit}"));
    // A detached HEAD, as in a pull request's checkout, holds the commit
    // itself. On a branch, a new commit changes the branch's ref file.
    let mut watched = vec![git(&["rev-parse", "--git-path", "HEAD"])];
    if let Some(branch) = git(&["symbolic-ref", "--quiet", "HEAD"]) {
        watched.push(git(&["rev-parse", "--git-path", &branch]));
    }
    for path in watched.into_iter().flatten() {
        tell_cargo(&format!("cargo::rerun-if-changed={path}"));
    }
}

/// Runs git with `args` and returns its trimmed output, or `None` when git is
/// missing or fails.
fn git(args: &[&str]) -> Option<String> {
    let output = Command::new("git").args(args).output().ok()?;
    if !output.status.success() {
        return None;
    }
    let text = String::from_utf8(output.stdout).ok()?;
    Some(text.trim().to_owned())
}

/// Prints one instruction to Cargo, which reads a build script's standard
/// output.
fn tell_cargo(instruction: &str) {
    #[expect(
        clippy::disallowed_macros,
        reason = "a build script talks to Cargo through standard output"
    )]
    {
        println!("{instruction}");
    }
}
