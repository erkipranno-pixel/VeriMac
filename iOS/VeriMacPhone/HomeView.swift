import SwiftUI
import VeriMacShared

struct HomeView: View {
    @Environment(Library.self) private var library
    @State private var path: [UUID] = []
    @State private var scanning = false

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if library.macs.isEmpty {
                    emptyState
                } else {
                    macList
                }
            }
            .navigationTitle("Checked Macs")
            .navigationDestination(for: UUID.self) { ReportView(macID: $0) }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        scanning = true
                    } label: {
                        Label("Scan a Mac", systemImage: "qrcode.viewfinder")
                    }
                }
            }
            .sheet(isPresented: $scanning) {
                ScannerView { summary in
                    let id = library.add(summary)
                    scanning = false
                    path = [id]
                }
            }
            .alert("VeriMac", isPresented: Binding(
                get: { library.problem != nil }, set: { if !$0 { library.problem = nil } }
            )) {
                Button("OK") { library.problem = nil }
            } message: {
                Text(library.problem ?? "")
            }
        }
    }

    private var emptyState: some View {
        ContentUnavailableView {
            Label("No Macs checked yet", systemImage: "laptopcomputer")
        } description: {
            Text("On the Mac you're looking at, open VeriMac, click Run check, then QR code. "
                 + "Scan it here to keep the result and work through the checks only you can do.")
        } actions: {
            Button("Scan a Mac") { scanning = true }
                .buttonStyle(.borderedProminent)
        }
    }

    private var macList: some View {
        List {
            ForEach(library.macs) { mac in
                NavigationLink(value: mac.id) {
                    MacRow(mac: mac)
                }
            }
            .onDelete { offsets in
                let ids = offsets.map { library.macs[$0].id }
                ids.forEach(library.remove)
            }
        }
    }
}

struct MacRow: View {
    let mac: CheckedMac

    var body: some View {
        let status = mac.summary.verdictValue?.status ?? .unverified
        let progress = mac.manualProgress
        HStack(spacing: 12) {
            Image(systemName: status.symbolName)
                .font(.title2)
                .foregroundStyle(status.color)
            VStack(alignment: .leading, spacing: 2) {
                Text(mac.summary.model ?? "Mac").font(.headline)
                Text(subtitle).font(.subheadline).foregroundStyle(.secondary)
                Text("Your checks: \(progress.done) of \(progress.total)")
                    .font(.caption)
                    .foregroundStyle(progress.done == progress.total ? .green : .secondary)
            }
        }
        .padding(.vertical, 2)
    }

    private var subtitle: String {
        let date = (mac.summary.reportDate ?? mac.savedAt).formatted(date: .abbreviated, time: .shortened)
        return [date, mac.summary.serialNumber].compactMap { $0 }.joined(separator: " · ")
    }
}
