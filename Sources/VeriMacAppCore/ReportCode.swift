import Foundation
import VeriMacKit
import VeriMacShared

public enum ReportCode {
    static func code(for status: Status) -> String {
        SummaryStatus(status).rawValue
    }

    public static func summary(of report: Report, testedPorts: Int?) -> ReportSummary {
        ReportSummary(
            format: ReportSummary.formatVersion,
            model: report.model,
            macOSVersion: report.macOSVersion,
            date: ISO8601DateFormatter().string(from: report.generatedAt),
            serialNumber: report.serialNumber,
            verdict: report.verdict.rawValue,
            checks: Dictionary(report.findings.map { ($0.id, code(for: $0.status)) }, uniquingKeysWith: { first, _ in first }),
            testedPorts: testedPorts)
    }

    public static func encode(_ report: Report, testedPorts: Int?) -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let data = (try? encoder.encode(summary(of: report, testedPorts: testedPorts))) ?? Data()
        return String(decoding: data, as: UTF8.self)
    }

    public static func decode(_ text: String) -> ReportSummary? {
        if case .report(let summary) = ReportSummary.read(text) { return summary }
        return nil
    }
}

extension SummaryStatus {
    public init(_ status: Status) {
        switch status {
        case .problem: self = .problem
        case .attention: self = .attention
        case .unverified: self = .unverified
        case .good: self = .good
        }
    }
}
