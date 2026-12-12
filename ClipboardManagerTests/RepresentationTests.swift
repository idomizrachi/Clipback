import AppKit
import CoreFoundation
import XCTest
@testable import ClipboardManager

final class RepresentationTests: XCTestCase {
    @MainActor
    func testAC12FinderFileReferenceSurvivesHistoryRoundTrip() async throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let file = directory.appendingPathComponent("Screenshot with spaces.png")
        let contents = Data([1, 2, 3, 4])
        try contents.write(to: file)
        let reference = try XCTUnwrap(CFURLCreateFileReferenceURL(nil, file as CFURL, nil)).takeRetainedValue()
        let referenceString = CFURLGetString(reference) as String
        XCTAssertTrue(referenceString.hasPrefix("file:///.file/id="))

        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let source = GeneralClipboardSource(pasteboard: board)
        let item = NSPasteboardItem()
        let filename = file.deletingPathExtension().lastPathComponent
        let utf16Type = NSPasteboard.PasteboardType("public.utf16-external-plain-text")
        let iconType = NSPasteboard.PasteboardType("com.apple.icns")
        let utf16 = try XCTUnwrap(filename.data(using: .utf16))
        let icon = Data([0x69, 0x63, 0x6e, 0x73, 0, 0, 0, 8])
        let expectedFlavors = [utf16Type: utf16, .string: Data(filename.utf8), iconType: icon]
        XCTAssertTrue(item.setString(referenceString, forType: .fileURL))
        XCTAssertTrue(item.setData(utf16, forType: utf16Type))
        XCTAssertTrue(item.setString(filename, forType: .string))
        XCTAssertTrue(item.setData(icon, forType: iconType))
        try autoreleasepool {
            let store = try HistoryStore(directory: directory)
            var captureError: Error?
            let monitor = ClipboardMonitor(source: source, onSnapshot: { snapshot in
                do { try store.capture(snapshot) } catch { captureError = error }
            })
            board.clearContents()
            XCTAssertTrue(board.writeObjects([item]))
            XCTAssertEqual(board.pasteboardItems?.first?.string(forType: .fileURL), referenceString)
            monitor.tick()
            let iconOnly = NSPasteboardItem()
            XCTAssertTrue(iconOnly.setData(icon, forType: iconType))
            board.clearContents()
            XCTAssertTrue(board.writeObjects([iconOnly]))
            monitor.tick()
            XCTAssertNil(captureError)
        }

        let store = try HistoryStore(directory: directory)
        let entries = try store.entries()
        XCTAssertEqual(entries.count, 1)
        let entry = try XCTUnwrap(entries.first)
        let saved = try XCTUnwrap(entry.snapshot.items.first)
        let savedURLString = try XCTUnwrap(saved["public.file-url"].flatMap { String(data: $0, encoding: .utf8) })
        XCTAssertFalse(savedURLString.hasPrefix("file:///.file/id="))
        let savedURL = try XCTUnwrap(URL(string: savedURLString))
        XCTAssertEqual(savedURL.resolvingSymlinksInPath().path, file.resolvingSymlinksInPath().path)
        XCTAssertEqual(Set(saved.keys), Set(expectedFlavors.keys.map(\.rawValue) + [NSPasteboard.PasteboardType.fileURL.rawValue]))
        for (type, bytes) in expectedFlavors {
            XCTAssertEqual(saved[type.rawValue], bytes, type.rawValue)
        }

        _ = try XCTUnwrap(source.write(entry.snapshot))
        let restoredItems = try XCTUnwrap(board.pasteboardItems)
        XCTAssertEqual(restoredItems.count, 1)
        let restoredItem = try XCTUnwrap(restoredItems.first)
        XCTAssertEqual(restoredItem.types.first, .fileURL)
        XCTAssertEqual(Set(restoredItem.types), Set(expectedFlavors.keys).union([.fileURL]))
        for (type, bytes) in expectedFlavors {
            XCTAssertEqual(restoredItem.data(forType: type), bytes, type.rawValue)
        }
        let urls = try XCTUnwrap(board.readObjects(forClasses: [NSURL.self],
                                                   options: [.urlReadingFileURLsOnly: true]) as? [URL])
        XCTAssertEqual(urls.count, 1)
        let restored = try XCTUnwrap(urls.first)
        XCTAssertEqual(restored.resolvingSymlinksInPath().path, file.resolvingSymlinksInPath().path)
        XCTAssertEqual(try Data(contentsOf: restored), contents)
    }

    @MainActor
    func testAC12RepresentationsOrderAndFileBoundariesRoundTrip() async throws {
        typealias Item = [String: Data]
        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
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
        let files = try ["test one.txt", "test two.txt"].map { name -> Item in
            let url = directory.appendingPathComponent(name)
            try Data(name.utf8).write(to: url)
            return [NSPasteboard.PasteboardType.fileURL.rawValue: Data(url.absoluteString.utf8)]
        }
        let groups: [[Item]] = [
            [rich], [["public.png":png]], [["public.tiff":tiff]],
            files,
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
    func testAC12MissingFileRestorePreservesPreviousClipboard() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let first = directory.appendingPathComponent("Still present.txt")
        let missing = directory.appendingPathComponent("Removed after copy.txt")
        for file in [first, missing] {
            try Data(file.lastPathComponent.utf8).write(to: file)
        }
        let fileURLType = NSPasteboard.PasteboardType.fileURL.rawValue
        let snapshot = ClipboardSnapshot(items: [first, missing].map {
            [fileURLType: Data($0.absoluteString.utf8), ClipboardSnapshot.plainTextType: Data($0.lastPathComponent.utf8)]
        })
        try FileManager.default.removeItem(at: missing)

        let board = NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        let source = GeneralClipboardSource(pasteboard: board)
        let oldText = "Clipboard content before failed restore"
        _ = try XCTUnwrap(source.write(ClipboardSnapshot(text: oldText)))
        let originalRevision = board.changeCount

        XCTAssertNil(source.write(snapshot))
        XCTAssertEqual(board.changeCount, originalRevision)
        XCTAssertEqual(board.string(forType: .string), oldText)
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
