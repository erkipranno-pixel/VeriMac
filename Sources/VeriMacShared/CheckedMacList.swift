import Foundation

/// A Mac the buyer scanned with the iPhone app, with their own manual checks and notes.
public struct CheckedMac: Codable, Equatable, Identifiable, Sendable {
    public let id: UUID
    public let summary: ReportSummary
    public let savedAt: Date
    /// Ids of the manual checks ticked off.
    public var doneChecks: Set<String>
    public var note: String

    public var manualChecks: [ManualCheck] { ManualChecklist.items(for: summary) }

    public var manualProgress: (done: Int, total: Int) {
        let items = manualChecks
        return (items.filter { doneChecks.contains($0.id) }.count, items.count)
    }
}

/// Every Mac checked so far, newest first. Saved as one JSON file on the iPhone.
public struct CheckedMacList: Codable, Equatable, Sendable {
    public private(set) var macs: [CheckedMac]

    public init(macs: [CheckedMac] = []) {
        self.macs = macs
    }

    /// Scanning the same QR code twice opens the earlier entry instead of adding a copy.
    @discardableResult
    public mutating func add(_ summary: ReportSummary, at date: Date) -> UUID {
        if let existing = macs.first(where: { $0.summary == summary }) { return existing.id }
        let mac = CheckedMac(id: UUID(), summary: summary, savedAt: date, doneChecks: [], note: "")
        macs.insert(mac, at: 0)
        return mac.id
    }

    public func mac(_ id: UUID) -> CheckedMac? {
        macs.first { $0.id == id }
    }

    public mutating func toggle(_ checkID: String, for macID: UUID) {
        guard let index = macs.firstIndex(where: { $0.id == macID }) else { return }
        if macs[index].doneChecks.remove(checkID) == nil { macs[index].doneChecks.insert(checkID) }
    }

    public mutating func setNote(_ note: String, for macID: UUID) {
        guard let index = macs.firstIndex(where: { $0.id == macID }) else { return }
        macs[index].note = note
    }

    public mutating func remove(_ macID: UUID) {
        macs.removeAll { $0.id == macID }
    }

    /// On iPhone the file is encrypted by iOS Data Protection and can't be read while the phone is locked.
    public func save(to url: URL) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        try encoder.encode(self).write(to: url, options: Self.writeOptions)
    }

    #if os(iOS)
    static let writeOptions: Data.WritingOptions = [.atomic, .completeFileProtection]
    #else
    static let writeOptions: Data.WritingOptions = [.atomic]
    #endif

    /// An empty list when nothing has been saved yet.
    public static func load(from url: URL) throws -> CheckedMacList {
        guard FileManager.default.fileExists(atPath: url.path) else { return CheckedMacList() }
        return try JSONDecoder().decode(CheckedMacList.self, from: Data(contentsOf: url))
    }
}
