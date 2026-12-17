import SwiftUI
import UIKit
import VeriMacShared

struct ReportView: View {
    @Environment(Library.self) private var library
    @Environment(\.dismiss) private var dismiss
    let macID: UUID
    @State private var note = ""
    @State private var confirmingDelete = false

    var body: some View {
        if let mac = library.mac(macID) {
            report(mac)
        } else {
            ContentUnavailableView("This Mac was deleted", systemImage: "trash")
        }
    }

    private func report(_ mac: CheckedMac) -> some View {
        let summary = mac.summary
        let progress = mac.manualProgress
        return List {
            Section {
                VerdictHeader(summary: summary)
            }

            Section("This Mac") {
                LabeledContent("Model", value: summary.model ?? "Unknown")
                if let version = summary.macOSVersion {
                    LabeledContent("macOS", value: version)
                }
                if let date = summary.reportDate {
                    LabeledContent("Checked", value: date.formatted(date: .abbreviated, time: .shortened))
                }
                if let serial = summary.serialNumber {
                    LabeledContent("Serial", value: serial)
                    Button {
                        UIPasteboard.general.string = serial
                    } label: {
                        Label("Copy serial number", systemImage: "doc.on.doc")
                    }
                }
                Link(destination: CheckCatalog.checkCoverageURL) {
                    Label("Check the serial on apple.com", systemImage: "safari")
                }
            }

            ForEach(SummaryStatus.displayOrder, id: \.self) { status in
                let results = summary.results.filter { $0.status == status }
                if !results.isEmpty {
                    Section {
                        ForEach(results, id: \.info.id) { CheckResultRow(result: $0) }
                    } header: {
                        Label("\(status.heading) (\(results.count))", systemImage: status.symbolName)
                            .foregroundStyle(status.color)
                    }
                }
            }

            Section {
                ForEach(mac.manualChecks) { item in
                    ManualCheckRow(item: item, done: mac.doneChecks.contains(item.id)) {
                        library.toggle(item.id, for: macID)
                    }
                }
            } header: {
                Text("Your checks (\(progress.done) of \(progress.total))")
            } footer: {
                Text("Software can't see these. Tick each one off as you check it.")
            }

            Section("Notes") {
                TextField("Price, seller, anything to remember", text: $note, axis: .vertical)
                    .onChange(of: note) { _, newValue in library.setNote(newValue, for: macID) }
            }

            Section {
                Button("Delete this Mac", role: .destructive) { confirmingDelete = true }
            }
        }
        .navigationTitle(summary.model ?? "Mac")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { note = mac.note }
        .confirmationDialog("Delete this Mac and your checks?", isPresented: $confirmingDelete,
                            titleVisibility: .visible) {
            Button("Delete", role: .destructive) {
                library.remove(macID)
                dismiss()
            }
        }
    }
}

struct VerdictHeader: View {
    let summary: ReportSummary

    var body: some View {
        let verdict = summary.verdictValue
        let status = verdict?.status ?? .unverified
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: status.symbolName)
                .font(.title)
                .foregroundStyle(status.color)
            VStack(alignment: .leading, spacing: 4) {
                Text(verdict?.headline ?? "Unknown result: see the report on the Mac.")
                    .font(.headline)
                Text(counts)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
    }

    private var counts: String {
        let results = summary.results
        return SummaryStatus.displayOrder.compactMap { status in
            let count = results.filter { $0.status == status }.count
            return count == 0 ? nil : "\(count) \(status.heading.lowercased())"
        }
        .joined(separator: " · ")
    }
}

struct CheckResultRow: View {
    let result: CheckResult

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Label {
                Text(result.info.title).fontWeight(.semibold)
            } icon: {
                Image(systemName: result.status.symbolName).foregroundStyle(result.status.color)
            }
            Text(result.info.about)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            if result.status != .good {
                Text(result.info.action)
                    .font(.subheadline)
                    .foregroundStyle(result.status.color)
            }
        }
        .padding(.vertical, 2)
    }
}

struct ManualCheckRow: View {
    let item: ManualCheck
    let done: Bool
    let toggle: () -> Void

    var body: some View {
        Button(action: toggle) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: done ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(done ? .green : .secondary)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title).foregroundStyle(.primary)
                    Text(item.detail).font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityAddTraits(done ? .isSelected : [])
    }
}

extension SummaryStatus {
    var color: Color {
        switch self {
        case .problem: .red
        case .attention: .orange
        case .unverified: .blue
        case .good: .green
        }
    }
}
