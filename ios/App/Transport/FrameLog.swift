import Foundation

/// In-memory log. Frame dumps are paced to one per direction and data id per
/// second, with the number skipped reported on the next line.
final class FrameLog: ObservableObject {
    struct Entry: Identifiable {
        let id: Int
        let text: String
    }

    @Published private(set) var entries: [Entry] = []
    private var nextID = 0
    private var pacing: [String: (last: Date, skipped: Int)] = [:]
    private let limit = 1000
    private let formatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "HH:mm:ss.SSS"
        return f
    }()

    var text: String { entries.map(\.text).joined(separator: "\n") }

    func info(_ message: String) { append(message, at: Date()) }

    func frame(_ direction: String, _ bytes: [UInt8]) {
        let now = Date()
        let key = "\(direction)\(bytes.count > 1 ? Int(bytes[1]) : -1)"
        var skipped = 0
        if let p = pacing[key] {
            if now.timeIntervalSince(p.last) < 1 {
                pacing[key] = (p.last, p.skipped + 1)
                return
            }
            skipped = p.skipped
        }
        pacing[key] = (now, 0)
        let hex = bytes.map { String(format: "%02X", $0) }.joined(separator: " ")
        append("\(direction) \(hex)" + (skipped > 0 ? " (+\(skipped) more)" : ""), at: now)
    }

    private func append(_ message: String, at date: Date) {
        entries.append(Entry(id: nextID, text: "\(formatter.string(from: date)) \(message)"))
        nextID += 1
        if entries.count > limit { entries.removeFirst(entries.count - limit) }
    }
}
