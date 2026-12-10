import AppKit
import XCTest
@testable import ClipboardManager

final class AccessTests: XCTestCase {
    private final class Board: ClipboardSource {
        var changeCount = 0
        var readAccessDenied = false
        var typesRead = 0
        var dataRead = 0
        var value = ""
        func itemTypes() -> [[String]] {
            typesRead += 1
            return [["public.utf8-plain-text"]]
        }
        func data(forType type: String, at index: Int) -> Data? {
            dataRead += 1
            return Data(value.utf8)
        }
    }

    @MainActor
    func testAC14PausePreservesHistoryAndResumesCapture() async throws {
        let dir=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer {try? FileManager.default.removeItem(at:dir)}
        let store=try HistoryStore(directory:dir)
        try store.capture("Previously saved")
        let board=Board()
        let monitor = ClipboardMonitor(source: board, onCapture: { text in
            do {
                try store.capture(text)
            } catch {
                XCTFail("Store error: " + String(describing: error))
            }
        })
        let picker = PickerController(store: store, monitor: monitor, write: { _ in nil })
        board.value="must never be stored"
        board.changeCount+=1
        board.readAccessDenied=true
        monitor.tick()
        XCTAssertEqual(board.typesRead,0)
        XCTAssertEqual(board.dataRead,0)
        XCTAssertFalse((monitor.pausedReason ?? "").isEmpty)
        XCTAssertEqual(try store.entries().map(\.text),["Previously saved"])
        try await Task.sleep(nanoseconds:600_000_000)
        picker.openPicker()
        try await Task.sleep(nanoseconds:500_000_000)
        XCTAssertTrue(picker.popover.isShown)
        let view=try XCTUnwrap(picker.popover.contentViewController?.view)
        let image=try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in:view.bounds))
        view.cacheDisplay(in:view.bounds,to:image)
        let attachment=XCTAttachment(data:try XCTUnwrap(image.representation(using:.png,properties:[:])),uniformTypeIdentifier:"public.png")
        attachment.name="AC14 paused picker";attachment.lifetime = .keepAlways;add(attachment)
        board.readAccessDenied = false
        monitor.tick()
        XCTAssertNil(monitor.pausedReason)
        XCTAssertEqual(try store.entries().map(\.text), ["Previously saved"])
        board.readAccessDenied = true
        board.value = "Second denied value"
        board.changeCount += 1
        monitor.tick()
        XCTAssertEqual(try store.entries().map(\.text), ["Previously saved"])

        board.readAccessDenied = false
        board.value = "New after permission restored"
        board.changeCount += 1
        monitor.tick()
        XCTAssertNil(monitor.pausedReason)
        XCTAssertEqual(try store.entries().map(\.text),["New after permission restored","Previously saved"])
        picker.popover.close()
    }
}
