import Foundation

/// Whether reference images can be compared against what this machine renders.
///
/// Snapshots are pixel comparisons, and a simulator does not rasterise identically across CPU
/// architectures. These references were recorded on an **x86_64** host; GitHub's macOS runners are
/// **arm64**, and every image differs there — text antialiasing, not layout. Loosening the
/// comparison until the two agree would weaken it everywhere, including on the machine where it can
/// be exact, so the snapshot suites simply do not run on CI.
///
/// This is a real narrowing of what CI checks, and worth being clear about: CI still compiles and
/// runs every other iOS-only test, which is the failure that actually went unnoticed for months
/// (the suites stopped compiling and nothing reported it). It does not verify rendering. Recording
/// on the same architecture CI uses is what would close that gap.
///
/// Note that these tests run *inside the simulator*, which does not inherit the host environment:
/// `xcodebuild` forwards only variables named `TEST_RUNNER_<NAME>`, stripping the prefix. So the
/// workflow sets `TEST_RUNNER_CI`, not `CI` — GitHub's own `CI=true` never reaches this process.
let snapshotsAreComparable = ProcessInfo.processInfo.environment["CI"] == nil
