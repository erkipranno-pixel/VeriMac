import Foundation
import Observation
import VeriMacShared

/// The Macs checked on this iPhone, saved after every change.
@Observable
final class Library {
    private(set) var list: CheckedMacList
    /// Shown once if the saved file couldn't be read (it's kept aside, not deleted).
    var problem: String?
    private let fileURL: URL

    init(fileURL: URL = URL.documentsDirectory.appending(path: "checked-macs.json")) {
        self.fileURL = fileURL
        do {
            list = try CheckedMacList.load(from: fileURL)
        } catch {
            list = CheckedMacList()
            problem = "Your saved Macs couldn't be read, so the list starts empty. The old file was kept."
            let kept = fileURL.deletingPathExtension().appendingPathExtension("unreadable.json")
            try? FileManager.default.moveItem(at: fileURL, to: kept)
        }
    }

    var macs: [CheckedMac] { list.macs }

    func mac(_ id: UUID) -> CheckedMac? { list.mac(id) }

    @discardableResult
    func add(_ summary: ReportSummary) -> UUID {
        let id = list.add(summary, at: .now)
        save()
        return id
    }

    func toggle(_ checkID: String, for macID: UUID) {
        list.toggle(checkID, for: macID)
        save()
    }

    func setNote(_ note: String, for macID: UUID) {
        list.setNote(note, for: macID)
        save()
    }

    func remove(_ macID: UUID) {
        list.remove(macID)
        save()
    }

    private func save() {
        do {
            try list.save(to: fileURL)
        } catch {
            problem = "Couldn't save: \(error.localizedDescription)"
        }
    }
}
