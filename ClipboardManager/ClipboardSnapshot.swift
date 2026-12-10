import Foundation

struct ClipboardSnapshot: Codable, Equatable {
    static let plainTextType = "public.utf8-plain-text"
    private static let utf16Types = ["public.utf16-external-plain-text", "public.utf16-plain-text"]
    private static let fileURLType = "public.file-url"
    static let supportedTypes = Set([plainTextType, fileURLType, "public.html", "public.rtf", "public.png", "public.tiff"] + utf16Types)

    let items: [[String: Data]]

    init(items: [[String: Data]]) {
        self.items = items
    }

    init(text: String) {
        items = text.isEmpty ? [] : [[Self.plainTextType: Data(text.utf8)]]
    }

    var plainText: String? {
        for item in items {
            if let data = item[Self.plainTextType], let text = String(data: data, encoding: .utf8), !text.isEmpty {
                return text
            }
            for type in Self.utf16Types {
                if let data = item[type], let text = String(data: data, encoding: .utf16), !text.isEmpty {
                    return text
                }
            }
        }
        return nil
    }

    var preview: String {
        let files = items.compactMap { item -> String? in
            guard let data = item[Self.fileURLType], let path = String(data: data, encoding: .utf8),
                  let url = URL(string: path), url.isFileURL else { return nil }
            return url.lastPathComponent
        }
        if !files.isEmpty { return files.joined(separator: ", ") }
        if let plainText { return plainText }
        if items.contains(where: { $0["public.rtf"] != nil || $0["public.html"] != nil }) { return "Rich text" }
        if items.contains(where: { $0["public.png"] != nil || $0["public.tiff"] != nil }) { return "Image" }
        return "Clipboard item"
    }
}
