import AppKit
import XCTest
@testable import ClipboardManager

final class RepresentationTests: XCTestCase {
    @MainActor
    func testAC12RepresentationsOrderAndFileBoundariesRoundTrip() async throws {
        typealias Item = [String: Data]
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: directory) }
        let source = GeneralClipboardSource(pasteboard: board)
        let text = "Distinctive fixture"
        let document = NSAttributedString(string: text, attributes: [.font: NSFont.boldSystemFont(ofSize: 16)])
        let range = NSRange(location: 0, length: document.length)
        let rtf = try document.data(from: range, documentAttributes: [.documentType: NSAttributedString.DocumentType.rtf])
        let html = Data("<b>Distinctive fixture</b>".utf8)
        let bitmap = try XCTUnwrap(NSBitmapImageRep(bitmapDataPlanes:nil, pixelsWide:2, pixelsHigh:1,
                                                   bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,
                                                   colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0))
        bitmap.setColor(.red, atX:0, y:0)
        bitmap.setColor(.blue, atX:1, y:0)
        let png = try XCTUnwrap(bitmap.representation(using:.png, properties:[:]))
        let tiff = try XCTUnwrap(bitmap.tiffRepresentation)
        let rich: Item = ["public.utf8-plain-text":Data(text.utf8), "public.rtf":rtf,"public.html":html]
        let groups: [[Item]] = [
            [rich], [["public.png":png]], [["public.tiff":tiff]],
            ["test one.txt","test two.txt"].map {
                ["public.file-url": Data(directory.appendingPathComponent($0).absoluteString.utf8)]
            }
        ]
        func seed(_ values:[Item], reversed:Bool = false) throws {
            let items = values.map { representations in
                let item = NSPasteboardItem()
                for type in representations.keys.sorted(by: { reversed ? $0 > $1 : $0 < $1 }) {
                    item.setData(representations[type]!, forType: .init(type))
                }
                return item
            }
            board.clearContents()
            XCTAssertTrue(board.writeObjects(items))
        }
        try autoreleasepool {
            let store = try HistoryStore(directory: directory)
            var captureError: Error?
            let monitor = ClipboardMonitor(source:source, onSnapshot: { snapshot in
                do {try store.capture(snapshot)} catch {captureError=error}
            })
            for representations in groups { try seed(representations); monitor.tick() }
            XCTAssertNil(captureError)
            let original = try store.entries()
            XCTAssertEqual(original.count,4)
            let richID = try XCTUnwrap(original.last?.id)
            try seed([rich], reversed:true)
            monitor.tick()
            XCTAssertNil(captureError)
            let promoted = try store.entries()
            XCTAssertEqual(promoted.count,4)
            XCTAssertEqual(promoted.first?.id,richID)
        }
        let reopened = try HistoryStore(directory:directory)
        let entries = try reopened.entries()
        XCTAssertEqual(entries.count,4)
        for (entry, expected) in zip(entries,[groups[0],groups[3],groups[2],groups[1]]) {
            _ = try XCTUnwrap(source.write(entry.snapshot))
            let items = try XCTUnwrap(board.pasteboardItems)
            XCTAssertEqual(items.count,expected.count)
            for (item, original) in zip(items,expected) {
                for (type, bytes) in original {
                    XCTAssertEqual(item.data(forType:.init(type)),bytes,"Original representation "+type)
                }
            }
        }
    }

    @MainActor
    func testAC12EarlierTextHistoryStillRestores() async throws {
        let root=URL(fileURLWithPath:#filePath).deletingLastPathComponent().deletingLastPathComponent()
        let fixture=root.appendingPathComponent("verification/T06/legacy-text.store")
        let directory=FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        defer {try? FileManager.default.removeItem(at:directory)}
        try FileManager.default.copyItem(at:fixture,to:directory.appendingPathComponent("History.store"))
        let store=try HistoryStore(directory:directory)
        let entries=try store.entries()
        XCTAssertEqual(entries.count,150)
        XCTAssertEqual(entries.first?.text,"Fixture 150")
        let board=NSPasteboard.withUniqueName()
        defer {board.releaseGlobally()}
        let old=try XCTUnwrap(entries.last)
        _=try XCTUnwrap(GeneralClipboardSource(pasteboard:board).write(old.snapshot))
        XCTAssertEqual(board.string(forType:.string),"Fixture 1")
    }
}
