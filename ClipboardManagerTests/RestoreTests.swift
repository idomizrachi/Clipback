import AppKit
import XCTest
@testable import ClipboardManager

final class RestoreTests: XCTestCase {
    private final class Board: ClipboardSource {
        var changeCount = 0
        var value = ""
        func itemTypes() -> [[String]] { [["public.utf8-plain-text"]] }
        func data(forType type: String, at index: Int) -> Data? { Data(value.utf8) }
        func write(_ text: String) -> Int {
            value = text
            changeCount += 1
            return changeCount
        }
    }

    @MainActor
    func testAC09SelfWriteErrorAndRetry() async throws {
        let board = Board()
        var captured: [String] = []
        let monitor = ClipboardMonitor(source: board) { captured.append($0) }
        let path = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: path) }
        let store = try HistoryStore(directory: path)
        try store.capture("Alpha")
        let item = try XCTUnwrap(store.entries().first)
        var shouldFail = true
        let picker = PickerController(store: store, monitor: monitor) { text in
            shouldFail ? nil : board.write(text)
        }
        try await Task.sleep(nanoseconds: 600_000_000)
        picker.openPicker()
        try await Task.sleep(nanoseconds: 400_000_000)
        XCTAssertTrue(picker.popover.isShown, "Fixture must show the picker before attempting restore")
        picker.restore(item)
        XCTAssertTrue(picker.popover.isShown)
        XCTAssertFalse((picker.restoreError ?? "").isEmpty)
        try await Task.sleep(nanoseconds: 350_000_000)
        let view = try XCTUnwrap(picker.popover.contentViewController?.view)
        view.layoutSubtreeIfNeeded()
        let bitmap = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
        view.cacheDisplay(in: view.bounds, to: bitmap)
        let png = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        let artifact = XCTAttachment(data: png, uniformTypeIdentifier: "public.png")
        artifact.name = "AC09 error state"
        artifact.lifetime = .keepAlways
        add(artifact)
        shouldFail = false
        picker.restore(item)
        XCTAssertEqual(board.value, "Alpha")
        XCTAssertFalse(picker.popover.isShown)
        XCTAssertNil(picker.restoreError)
        monitor.tick()
        XCTAssertTrue(captured.isEmpty)
        _ = board.write("external")
        monitor.tick()
        XCTAssertEqual(captured, ["external"])
    }
}
