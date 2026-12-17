import Foundation

/// How one check turned out, from the buyer's point of view.
public enum Status: String, Codable, Sendable, CaseIterable {
    /// A red flag: don't pay until it's resolved.
    case problem
    /// Not necessarily fraud, but the buyer should look at it or ask the seller.
    case attention
    /// The scanner couldn't decide; the buyer has to check it by hand.
    case unverified
    /// Nothing wrong found.
    case good

    /// Higher is worse. Used to combine several signals into one status.
    var severity: Int {
        switch self {
        case .good: 0
        case .unverified: 1
        case .attention: 2
        case .problem: 3
        }
    }

    static func worst(_ statuses: [Status]) -> Status {
        statuses.max(by: { $0.severity < $1.severity }) ?? .good
    }

    /// Worst news first: the order every report is shown in.
    public static let displayOrder: [Status] = [.problem, .attention, .unverified, .good]

    public var heading: String {
        switch self {
        case .problem: "PROBLEMS"
        case .attention: "NEEDS ATTENTION"
        case .unverified: "COULDN'T VERIFY: CHECK BY HAND"
        case .good: "GOOD"
        }
    }

    public var symbol: String {
        switch self {
        case .problem: "✖"
        case .attention: "⚠"
        case .unverified: "?"
        case .good: "✔"
        }
    }
}

/// The result of one check, written for a non-technical buyer.
public struct Finding: Codable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let status: Status
    /// One sentence saying what was found.
    public let summary: String
    /// Supporting facts (what the scanner actually saw).
    public let details: [String]
    /// What the buyer should do about it, if anything.
    public let advice: String?

    public init(
        id: String,
        title: String,
        status: Status,
        summary: String,
        details: [String] = [],
        advice: String? = nil
    ) {
        self.id = id
        self.title = title
        self.status = status
        self.summary = summary
        self.details = details
        self.advice = advice
    }
}

/// The overall conclusion of a scan. Never claims a Mac is "legit": only that no red flags were found.
public enum Verdict: String, Codable, Sendable {
    case redFlags
    case checkItems
    case noRedFlags

    static func from(_ findings: [Finding]) -> Verdict {
        if findings.contains(where: { $0.status == .problem }) { return .redFlags }
        if findings.contains(where: { $0.status == .attention }) { return .checkItems }
        return .noRedFlags
    }

    public var headline: String {
        switch self {
        case .redFlags: "RED FLAGS FOUND. Don't pay until they're resolved."
        case .checkItems: "CHECK THE ITEMS BELOW before you pay."
        case .noRedFlags: "No red flags found. This is not a guarantee: finish the manual checks below."
        }
    }

    /// The status whose color and symbol represent this verdict.
    public var status: Status {
        switch self {
        case .redFlags: .problem
        case .checkItems: .attention
        case .noRedFlags: .good
        }
    }

    public var symbol: String { status.symbol }
}

public struct Report: Codable, Sendable {
    /// Shown at the end of every report, whatever the verdict.
    public static let manualChecksReminder = "Software can't see everything. Before paying, also: compare the "
        + "serial number with the sticker on the case, and have the seller erase the Mac and set it up in front of you."

    public let tool: String
    public let version: String
    public let generatedAt: Date
    public let macOSVersion: String?
    public let model: String?
    /// As shown to the buyer: hidden except for the last characters when the scan was redacted.
    public let serialNumber: String?
    public let deepScan: Bool
    public let verdict: Verdict
    public let findings: [Finding]

    public init(
        version: String,
        generatedAt: Date,
        macOSVersion: String?,
        model: String?,
        deepScan: Bool,
        findings: [Finding],
        serialNumber: String? = nil
    ) {
        self.tool = "VeriMac"
        self.version = version
        self.generatedAt = generatedAt
        self.macOSVersion = macOSVersion
        self.model = model
        self.serialNumber = serialNumber
        self.deepScan = deepScan
        self.verdict = Verdict.from(findings)
        self.findings = findings
    }

    public func findings(with status: Status) -> [Finding] {
        findings.filter { $0.status == status }
    }

    /// Adds the results of a full (admin) scan: its findings replace the ones with the same id.
    public func merging(_ other: Report) -> Report {
        let replacements = Dictionary(other.findings.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let existing = Set(findings.map(\.id))
        let merged = findings.map { replacements[$0.id] ?? $0 } + other.findings.filter { !existing.contains($0.id) }
        return Report(version: version, generatedAt: generatedAt, macOSVersion: macOSVersion ?? other.macOSVersion,
                      model: model ?? other.model, deepScan: deepScan || other.deepScan, findings: merged,
                      serialNumber: serialNumber ?? other.serialNumber)
    }

    public func jsonData() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        return try encoder.encode(self)
    }
}
