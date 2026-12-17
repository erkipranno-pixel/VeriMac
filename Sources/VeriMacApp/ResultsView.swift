import VeriMacKit
import SwiftUI
import VeriMacAppCore

struct ResultsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        if let report = model.report {
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    VerdictBanner(report: report)
                    actions(report)
                    fullScanStatus
                    ForEach(Status.displayOrder, id: \.self) { status in
                        let findings = report.findings(with: status)
                        if !findings.isEmpty {
                            FindingSection(status: status, findings: findings)
                        }
                    }
                    PortSummary(ports: model.testedPorts) { model.showingPortTest = true }
                    Text(Report.manualChecksReminder)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                .padding(24)
            }
        }
    }

    private func actions(_ report: Report) -> some View {
        HStack(spacing: 10) {
            if !report.deepScan {
                Button {
                    model.runFullScan()
                } label: {
                    Label("Full scan…", systemImage: "lock.open")
                }
                .help("Asks for an administrator password, then asks Apple whether an organization owns this Mac.")
                .disabled(model.fullScanState == .running)
            }
            Button {
                model.showingPortTest = true
            } label: {
                Label("Test USB ports", systemImage: "cable.connector")
            }
            Button {
                model.showingQRCode = true
            } label: {
                Label("QR code", systemImage: "qrcode")
            }
            Button {
                model.exportPDF()
            } label: {
                Label("Export PDF…", systemImage: "square.and.arrow.up")
            }
            Spacer()
            Button("Scan again") { model.runScan() }
        }
        .controlSize(.large)
    }

    @ViewBuilder private var fullScanStatus: some View {
        switch model.fullScanState {
        case .idle:
            EmptyView()
        case .running:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Full scan: waiting for the administrator password…").foregroundStyle(.secondary)
            }
        case .failed(let message):
            Label("The full scan didn't finish: \(message)", systemImage: "exclamationmark.triangle")
                .foregroundStyle(.red)
                .textSelection(.enabled)
        }
    }
}

struct VerdictBanner: View {
    let report: Report

    var body: some View {
        let status = report.verdict.status
        VStack(alignment: .leading, spacing: 6) {
            Label {
                Text(report.verdict.headline).font(.title2.weight(.semibold))
            } icon: {
                Image(systemName: status.iconName).foregroundStyle(status.color)
            }
            Text(facts).foregroundStyle(.secondary).textSelection(.enabled)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(status.color.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
        .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(status.color.opacity(0.35)))
    }

    private var facts: String {
        [
            report.model,
            report.macOSVersion.map { "macOS \($0)" },
            report.serialNumber.map { "Serial \($0)" },
            report.deepScan ? "Full scan" : "Standard scan",
        ].compactMap { $0 }.joined(separator: " · ")
    }
}

struct FindingSection: View {
    let status: Status
    let findings: [Finding]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("\(status.friendlyHeading) (\(findings.count))", systemImage: status.iconName)
                .font(.headline)
                .foregroundStyle(status.color)
            VStack(spacing: 0) {
                ForEach(Array(findings.enumerated()), id: \.element.id) { index, finding in
                    if index > 0 { Divider() }
                    FindingRow(finding: finding).padding(.vertical, 8).padding(.horizontal, 12)
                }
            }
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 10))
        }
    }
}

struct FindingRow: View {
    let finding: Finding
    @State private var expanded: Bool

    init(finding: Finding) {
        self.finding = finding
        _expanded = State(initialValue: finding.status != .good)
    }

    private var hasMore: Bool { !finding.details.isEmpty || finding.advice != nil }

    var body: some View {
        if hasMore {
            DisclosureGroup(isExpanded: $expanded) {
                VStack(alignment: .leading, spacing: 5) {
                    ForEach(finding.details, id: \.self) { detail in
                        Text("• \(detail)").foregroundStyle(.secondary)
                    }
                    if let advice = finding.advice {
                        Label(advice, systemImage: "arrow.right.circle")
                            .foregroundStyle(finding.status.color)
                    }
                }
                .textSelection(.enabled)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, 26)
                .padding(.top, 4)
            } label: {
                header
            }
        } else {
            header.frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: finding.status.iconName).foregroundStyle(finding.status.color)
            VStack(alignment: .leading, spacing: 2) {
                Text(finding.title).fontWeight(.semibold)
                Text(finding.summary).foregroundStyle(.secondary).textSelection(.enabled)
            }
        }
    }
}

struct PortSummary: View {
    let ports: [TestedPort]?
    let openTest: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("USB ports", systemImage: "cable.connector").font(.headline)
            Group {
                if let ports, !ports.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(ports, id: \.number) { port in
                            Label(port.line, systemImage: "checkmark.circle.fill")
                                .foregroundStyle(.primary)
                        }
                        Button("Test more ports", action: openTest).buttonStyle(.link)
                    }
                } else {
                    HStack {
                        Text("Not tested yet. Plug your phone into each port to check they work.")
                            .foregroundStyle(.secondary)
                        Button("Test USB ports", action: openTest).buttonStyle(.link)
                    }
                }
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 10))
        }
    }
}
