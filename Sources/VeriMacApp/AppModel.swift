import AppKit
import VeriMacKit
import SwiftUI
import UniformTypeIdentifiers
import VeriMacAppCore

/// What checks that need admin rights tell the buyer inside the app.
let appAdminAdvice = "Click “Full scan” and enter an administrator password."

@MainActor
final class AppModel: ObservableObject {
    enum Phase: Equatable {
        case welcome
        case scanning(current: String)
        case results
    }

    enum FullScanState: Equatable {
        case idle
        case running
        case failed(String)
    }

    @Published var phase: Phase = .welcome
    @Published private(set) var report: Report?
    @Published private(set) var fullScanState: FullScanState = .idle
    @Published var showingPortTest = false
    @Published var showingQRCode = false
    @Published private(set) var portTest: PortTest?
    @Published private(set) var lastPortEvent: PortTest.Event?
    @Published var notice: String?
    @Published var confirmingRemoval = false

    private var portTimer: Timer?

    /// nil until the buyer has opened the port test.
    var testedPorts: [TestedPort]? { portTest?.ports }

    // MARK: Scanning

    func runScan() {
        phase = .scanning(current: "Starting")
        fullScanState = .idle
        Task.detached(priority: .userInitiated) { [weak self] in
            let context = CheckContext(
                runner: ProcessCommandRunner(),
                files: LocalFileInspector(),
                options: ScanOptions(hidePeople: true, adminAdvice: appAdminAdvice))
            let report = Scanner.scan(context, progress: { check in
                let title = check.title
                Task { @MainActor in self?.phase = .scanning(current: title) }
            })
            await MainActor.run {
                self?.report = report
                self?.phase = .results
            }
        }
    }

    /// The command-line scanner ships inside the app, next to the app's own program.
    private var toolPath: String? {
        let path = Bundle.main.executableURL?.deletingLastPathComponent().appendingPathComponent("verimac").path
        return path.flatMap { FileManager.default.isExecutableFile(atPath: $0) ? $0 : nil }
    }

    func runFullScan() {
        guard let toolPath else {
            fullScanState = .failed("The scanner tool is missing from the app. Rebuild it with scripts/build-app.sh.")
            return
        }
        fullScanState = .running
        Task.detached(priority: .userInitiated) { [weak self] in
            let outcome = AdminScan.run(toolPath: toolPath)
            await MainActor.run { self?.apply(outcome) }
        }
    }

    private func apply(_ outcome: AdminScan.Outcome) {
        switch outcome {
        case .report(let deep):
            report = report?.merging(deep) ?? deep
            fullScanState = .idle
        case .cancelled:
            fullScanState = .idle
        case .failed(let message):
            fullScanState = .failed(message)
        }
    }

    // MARK: Port test

    func startPortPolling() {
        if portTest == nil {
            portTest = PortTest(start: SystemPorts.snapshot())
        }
        portTimer?.invalidate()
        portTimer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.pollPorts() }
        }
    }

    func stopPortPolling() {
        portTimer?.invalidate()
        portTimer = nil
    }

    func restartPortTest() {
        portTest = PortTest(start: SystemPorts.snapshot())
        lastPortEvent = nil
    }

    private func pollPorts() {
        guard var test = portTest else { return }
        let events = test.update(with: SystemPorts.snapshot())
        portTest = test
        if let last = events.last { lastPortEvent = last }
    }

    // MARK: Sharing the result

    var qrText: String? {
        report.map { ReportCode.encode($0, testedPorts: testedPorts?.count) }
    }

    // MARK: Leaving nothing behind

    /// Moves VeriMac to the Trash and quits, so nothing stays on the seller's Mac.
    func removeFromThisMac() {
        let app = Bundle.main.bundleURL
        do {
            try FileManager.default.trashItem(at: app, resultingItemURL: nil)
            NSApp.terminate(nil)
        } catch {
            // Apps opened straight from Downloads run from a read-only copy macOS makes ("App Translocation").
            notice = "VeriMac couldn't move itself to the Trash. Quit VeriMac, then drag it from the Downloads "
                + "folder (or wherever it was opened from) to the Trash."
        }
    }

    func exportPDF() {
        guard let report else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.pdf]
        let date = ISO8601DateFormatter.string(from: report.generatedAt, timeZone: .current, formatOptions: [.withFullDate])
        panel.nameFieldStringValue = "VeriMac report \(date).pdf"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try ReportDocument.pdfData(for: report, ports: testedPorts).write(to: url)
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } catch {
            notice = "Couldn't save the PDF: \(error.localizedDescription)"
        }
    }
}
