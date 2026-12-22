import AppDomain
import CalculatorFeature
import EditorFeature
import Foundation
import HomeFeature
import SnapshotTesting
import SwiftRex
import SwiftRexArchitecture
import SwiftUI
import Testing
import UIKit
import Vitral

/// Every snapshot suite, one test at a time: each takes the screen while it's drawn.
@Suite("Snapshots", .serialized, .enabled(if: snapshotsAreComparable))
@MainActor
struct SnapshotTests {}

// MARK: - Devices

/// A screen to draw on: its size, and the traits the app would report for it.
struct SnapshotDevice {
    let name: String
    let size: CGSize
    let traits: DeviceTraits

    static let iPhone = SnapshotDevice(
        name: "iphone", size: CGSize(width: 390, height: 844),
        traits: DeviceTraits(isDark: false, isCompactWidth: true, isCompactHeight: false)
    )
    static let iPad = SnapshotDevice(
        name: "ipad", size: CGSize(width: 1194, height: 834),
        traits: DeviceTraits(isDark: false, isCompactWidth: false, isCompactHeight: false)
    )
}

/// A state that holds the screen's traits, so a test can say which screen it's on.
protocol HasDeviceTraits {
    var traits: DeviceTraits { get set }
}

extension EditorFeature.State: HasDeviceTraits {}
extension CalculatorFeature.State: HasDeviceTraits {}
extension HomeModule.State: HasDeviceTraits {}

// MARK: - Feature under test

/// A feature's view over an inert store (identity behavior), on whichever device it's drawn.
@MainActor
struct TestFeature<F: Feature> where F.State: HasDeviceTraits {
    let initial: F.State
    let environment: F.Environment

    /// Inside a navigation stack and with the app's finish, as `AppRootView` shows it: the toolbars are the stack's.
    func view(on device: SnapshotDevice) -> some View {
        var state = initial
        state.traits = device.traits
        let store = Store(initial: state, behavior: Behavior<F.Action, F.State, F.Environment>.identity, environment: environment)
        return NavigationStack { F.view(store: store, environment: environment) }
            .controlFinish(.glass(.clear).sheen(.aqua(0.25)))
            .scheme(device.traits.isDark ? .dark : .light)
    }
}

/// Compares the feature with its reference on each device.
@MainActor
func snap<F: Feature>(
    _ feature: TestFeature<F>,
    named baseName: String,
    on devices: [SnapshotDevice] = [.iPhone, .iPad],
    testName: String = #function,
    file: StaticString = #filePath,
    line: UInt = #line
) async throws where F.State: HasDeviceTraits {
    for device in devices {
        let image = try await draw(feature.view(on: device), on: device)
        assertSnapshot(of: image, as: .screen, named: "\(baseName)-\(device.name)",
                       file: file, testName: testName, line: line)
    }
}

// MARK: - Comparing

extension Snapshotting where Value == UIImage, Format == UIImage {
    /// Glass is shaded a little differently from one run to the next (up to 20 levels of 255, seen over whole
    /// bars), so a pixel counts as different past 32 levels, and an image past 20 such pixels: less than one digit.
    static var screen: Self {
        let exact = Diffing<UIImage>.image
        return Snapshotting(
            pathExtension: "png",
            diffing: .diff(toData: exact.toData, fromData: exact.fromData) { reference, image in
                differentPixels(reference, image).map { $0 <= 20 } == true ? nil : exact.diffV2(reference, image)
            }
        )
    }
}

/// How many pixels differ by more than 32 levels in some channel; `nil` when the sizes differ.
private func differentPixels(_ lhs: UIImage, _ rhs: UIImage) -> Int? {
    guard let lhs = lhs.cgImage, let rhs = rhs.cgImage, lhs.width == rhs.width, lhs.height == rhs.height,
          let left = rgba(lhs), let right = rgba(rhs) else { return nil }
    // A plain loop over the buffers: these are debug builds, where closures per byte take seconds an image.
    return left.withUnsafeBufferPointer { left in
        right.withUnsafeBufferPointer { right in
            var count = 0
            var pixel = 0
            while pixel < left.count {
                if abs(Int32(left[pixel]) - Int32(right[pixel])) > 32
                    || abs(Int32(left[pixel + 1]) - Int32(right[pixel + 1])) > 32
                    || abs(Int32(left[pixel + 2]) - Int32(right[pixel + 2])) > 32 { count += 1 }
                pixel += 4
            }
            return count
        }
    }
}

/// The image's pixels in one format, whichever it was stored in.
private func rgba(_ image: CGImage) -> [UInt8]? {
    var bytes = [UInt8](repeating: 0, count: image.width * image.height * 4)
    let isDrawn = bytes.withUnsafeMutableBytes { buffer in
        CGContext(
            data: buffer.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
            bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ).map { $0.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height)) } != nil
    }
    return isDrawn ? bytes : nil
}

// MARK: - Drawing

/// `view` as a window of the host app shows it, once two captures in a row are the same.
@MainActor
private func draw(_ view: some View, on device: SnapshotDevice) async throws -> UIImage {
    let scene = try #require(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
    let window = UIWindow(windowScene: scene)
    window.frame = CGRect(origin: .zero, size: device.size)
    window.traitOverrides.horizontalSizeClass = device.traits.isCompactWidth ? .compact : .regular
    window.traitOverrides.verticalSizeClass = device.traits.isCompactHeight ? .compact : .regular
    window.overrideUserInterfaceStyle = device.traits.isDark ? .dark : .light
    window.rootViewController = UIHostingController(rootView: view)
    // Nothing moves: a spinner stays at its first frame.
    UIView.setAnimationsEnabled(false)
    window.layer.speed = 0
    window.isHidden = false
    defer {
        window.isHidden = true
        window.rootViewController = nil
    }

    var last = capture(window)
    for _ in 0 ..< 20 {
        try await Task.sleep(for: .milliseconds(100))
        let next = capture(window)
        if pixels(next) == pixels(last) { return next }
        last = next
    }
    Issue.record("The screen was still changing after 20 captures")
    return last
}

private func pixels(_ image: UIImage) -> Data? {
    image.cgImage?.dataProvider?.data as Data?
}

@MainActor
private func capture(_ window: UIWindow) -> UIImage {
    let format = UIGraphicsImageRendererFormat()
    // One pixel per point in standard colour: a tenth of the size in git of what the screen has.
    format.scale = 1
    format.preferredRange = .standard
    return UIGraphicsImageRenderer(bounds: window.bounds, format: format).image { _ in
        window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
    }
}
