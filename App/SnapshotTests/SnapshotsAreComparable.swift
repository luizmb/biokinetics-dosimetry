import Foundation

/// Whether reference images can be compared against what this machine renders.
///
/// Snapshots are pixel comparisons, and a simulator does not rasterise identically across CPU
/// architectures. The references are recorded on an **x86_64** Mac, so CI compares them in its own
/// job, on an Intel runner with the same Xcode and iOS. The job that runs everything else is on
/// **arm64** and sets `CI` to skip them.
///
/// These tests run *inside the simulator*, which does not inherit the host environment:
/// `xcodebuild` forwards only variables named `TEST_RUNNER_<NAME>`, stripping the prefix. So that
/// job sets `TEST_RUNNER_CI`, not `CI` — GitHub's own `CI=true` never reaches this process.
let snapshotsAreComparable = ProcessInfo.processInfo.environment["CI"] == nil
