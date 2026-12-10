import AppKit
import XCTest

final class AppBundleTests: XCTestCase {
    func testAC01BuiltAppHasExecutable() throws {
        let products = Bundle(for: Self.self).bundleURL.deletingLastPathComponent()
        let url = Bundle.main.bundleIdentifier == "local.clipboardmanager.app"
            ? Bundle.main.bundleURL
            : products.appendingPathComponent("ClipboardManager.app")
        let bundle = try XCTUnwrap(Bundle(url: url))
        let executable = try XCTUnwrap(bundle.executableURL)
        XCTAssertTrue(FileManager.default.isExecutableFile(atPath: executable.path))
    }
}
