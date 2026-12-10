import Foundation
import XCTest
@testable import ClipboardManager

final class RetentionTests: XCTestCase {
    @MainActor
    func testAC11TrimImmediatelyAndKeepLimitAcrossRelaunch() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let suite = "local.clipboardmanager.tests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer {
            defaults.removePersistentDomain(forName: suite)
            try? FileManager.default.removeItem(at: folder)
        }
        try autoreleasepool {
            let store = try HistoryStore(directory: folder, defaults: defaults)
            XCTAssertEqual(store.limit, 200)
            for n in 1...150 { try store.capture(String(n)) }
            try store.setLimit(100)
            XCTAssertEqual(try store.entries().map(\.text), (51...150).reversed().map(String.init))
            try store.setLimit(10)
            XCTAssertEqual(try store.entries().map(\.text), (141...150).reversed().map(String.init))
        }
        let reopened = try HistoryStore(directory: folder, defaults: XCTUnwrap(UserDefaults(suiteName: suite)))
        XCTAssertEqual(reopened.limit, 10)
        try reopened.setLimit(200)
        XCTAssertEqual(try reopened.entries().count, 10)
        try reopened.capture("new")
        XCTAssertEqual(try reopened.entries().map(\.text), ["new"]+(141...150).reversed().map(String.init))
    }
}
