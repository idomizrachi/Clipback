import Foundation
import XCTest
@testable import ClipboardManager

final class HistoryTests: XCTestCase {
    private func freshDirectory() throws -> URL {
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: path, withIntermediateDirectories: true)
        addTeardownBlock { try FileManager.default.removeItem(at: path) }
        return path
    }

    @MainActor
    func testAC05IdentityOrderAndPromotionSurviveReopen() async throws {
        let directory = try freshDirectory()
        let firstID = try autoreleasepool {
            let store = try HistoryStore(directory: directory)
            try store.capture("A")
            let id = try XCTUnwrap(store.entries().first?.id)
            try store.capture("B")
            try store.capture("A")
            let rows = try store.entries()
            XCTAssertEqual(rows.map(\.text), ["A", "B"])
            XCTAssertEqual(rows.first?.id, id)
            return id
        }
        let reopened = try HistoryStore(directory: directory)
        let rows = try reopened.entries()
        XCTAssertEqual(rows.map(\.text), ["A", "B"])
        XCTAssertEqual(rows.first?.id, firstID)
    }

    @MainActor
    func testAC06DefaultRetentionSurvivesReopen() async throws {
        let directory = try freshDirectory()
        try autoreleasepool {
            let store = try HistoryStore(directory: directory)
            for i in 1...201 { try store.capture(String(i)) }
        }
        let store = try HistoryStore(directory: directory)
        XCTAssertEqual(try store.entries().map(\.text), (2...201).reversed().map(String.init))
    }
}
