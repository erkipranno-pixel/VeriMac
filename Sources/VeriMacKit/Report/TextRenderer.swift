import Foundation

/// Turns a report into text for Terminal, worst news first.
public struct TextRenderer {
    public let useColor: Bool

    public init(useColor: Bool) {
        self.useColor = useColor
    }

    private enum Style: String {
        case bold = "1", dim = "2", red = "31", green = "32", yellow = "33", cyan = "36"
    }

    private static func style(for status: Status) -> Style {
        switch status {
        case .problem: .red
        case .attention: .yellow
        case .unverified: .cyan
        case .good: .green
        }
    }

    public func render(_ report: Report) -> String {
        var lines: [String] = []
        lines.append(paint("VeriMac \(report.version): used Mac inspection report", .bold))
        let facts = [report.model, report.macOSVersion.map { "macOS \($0)" }, Self.format(report.generatedAt)]
        lines.append(paint(facts.compactMap { $0 }.joined(separator: " · "), .dim))
        if !report.deepScan {
            lines.append(paint("Standard scan. For the full scan (needs an admin password), run: sudo verimac", .dim))
        }
        lines.append("")
        let verdictStyle = Self.style(for: report.verdict.status)
        lines.append(paint("\(report.verdict.symbol) \(report.verdict.headline)", verdictStyle, .bold))
        lines.append("")

        for status in Status.displayOrder {
            let findings = report.findings(with: status)
            guard !findings.isEmpty else { continue }
            let style = Self.style(for: status)
            lines.append(paint("\(status.symbol) \(status.heading) (\(findings.count))", style, .bold))
            for finding in findings {
                if status == .good {
                    lines.append("  \(paint(status.symbol, style)) \(finding.title): \(finding.summary)")
                    continue
                }
                lines.append("  \(paint(status.symbol, style)) \(paint(finding.title, .bold))")
                lines.append("    \(finding.summary)")
                lines.append(contentsOf: finding.details.map { "    • \($0)" })
                if let advice = finding.advice {
                    lines.append("    \(paint("→ \(advice)", style))")
                }
                lines.append("")
            }
            if status == .good { lines.append("") }
        }

        lines.append(paint(Report.manualChecksReminder, .dim))
        return lines.joined(separator: "\n")
    }

    private func paint(_ text: String, _ styles: Style...) -> String {
        guard useColor, !styles.isEmpty else { return text }
        let codes = styles.map(\.rawValue).joined(separator: ";")
        return "\u{1B}[\(codes)m\(text)\u{1B}[0m"
    }

    private static func format(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd HH:mm"
        return formatter.string(from: date)
    }
}
