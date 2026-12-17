import Compression
import Foundation

/// The short summary the Mac app shows as a QR code and the iPhone app scans.
/// Plain JSON with short keys, so the code stays small and any camera can at least show it as text.
public struct ReportSummary: Codable, Equatable, Sendable {
    public static let formatVersion = 1

    public let format: Int
    public let model: String?
    public let macOSVersion: String?
    /// ISO 8601, e.g. "2027-01-15T08:00:00Z".
    public let date: String
    public let serialNumber: String?
    /// "redFlags", "checkItems" or "noRedFlags".
    public let verdict: String
    /// Check id → "p" problem, "a" needs attention, "u" couldn't verify, "g" good.
    public let checks: [String: String]
    /// nil when the port test wasn't run.
    public let testedPorts: Int?

    public init(format: Int, model: String?, macOSVersion: String?, date: String, serialNumber: String?,
                verdict: String, checks: [String: String], testedPorts: Int?) {
        self.format = format
        self.model = model
        self.macOSVersion = macOSVersion
        self.date = date
        self.serialNumber = serialNumber
        self.verdict = verdict
        self.checks = checks
        self.testedPorts = testedPorts
    }

    enum CodingKeys: String, CodingKey {
        case format = "v"
        case model = "m"
        case macOSVersion = "os"
        case date = "d"
        case serialNumber = "sn"
        case verdict = "r"
        case checks = "c"
        case testedPorts = "p"
    }

    public enum Reading: Equatable, Sendable {
        case report(ReportSummary)
        /// Made by a newer version of the Mac app: update the iPhone app.
        case newerFormat
        case notAReport
    }

    /// Reads the text of a scanned QR code or pasted text: a link to the web reader, or the plain JSON that
    /// earlier versions of the Mac app showed.
    public static func read(_ text: String) -> Reading {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.utf8.count <= maxTextLength else { return .notAReport }
        if let components = URLComponents(string: text), components.scheme != nil {
            guard components.scheme == "https", let fragment = components.percentEncodedFragment,
                  fragment.hasPrefix(linkKey),
                  let packed = Data(base64URLEncoded: String(fragment.dropFirst(linkKey.count))),
                  let json = unpack(packed)
            else { return .notAReport }
            return read(json: json)
        }
        return read(json: Data(text.utf8))
    }

    private static func read(json data: Data) -> Reading {
        struct Version: Decodable { let v: Int }
        guard let version = try? JSONDecoder().decode(Version.self, from: data) else { return .notAReport }
        if version.v > formatVersion { return .newerFormat }
        guard version.v == formatVersion, let summary = try? JSONDecoder().decode(ReportSummary.self, from: data)
        else { return .notAReport }
        return .report(summary)
    }

    // MARK: Link to the web reader

    /// The web page that shows a summary on any phone: this project's GitHub Pages site.
    public static let readerURL = URL(string: "https://erkipranno-pixel.github.io/VeriMac/")!
    static let linkKey = "r="
    /// A scanned link is at most a few hundred characters; anything far longer isn't ours.
    static let maxTextLength = 4_096
    /// The packed JSON may unpack to at most this much, so a tiny crafted link can't unpack to gigabytes.
    static let maxUnpackedSize = 64 * 1_024

    /// A link to the web reader with this summary packed after "#". Browsers never send the part after "#" to
    /// the server, so the result is read on the phone itself. Packed means JSON, then raw DEFLATE, then
    /// base64url: about 400 characters for a full report.
    public func link(base: URL = ReportSummary.readerURL) -> URL {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys, .withoutEscapingSlashes]
        let json = (try? encoder.encode(self)) ?? Data()
        var components = URLComponents(url: base, resolvingAgainstBaseURL: false) ?? URLComponents()
        components.percentEncodedFragment = Self.linkKey + Self.pack(json).base64URLEncodedString()
        return components.url ?? base
    }

    static func pack(_ data: Data) -> Data {
        guard !data.isEmpty else { return Data() }
        let capacity = data.count + 1_024
        var output = Data(count: capacity)
        let written = output.withUnsafeMutableBytes { out in
            data.withUnsafeBytes { input in
                compression_encode_buffer(
                    out.bindMemory(to: UInt8.self).baseAddress!, capacity,
                    input.bindMemory(to: UInt8.self).baseAddress!, data.count, nil, COMPRESSION_ZLIB)
            }
        }
        return output.prefix(written)
    }

    static func unpack(_ data: Data) -> Data? {
        guard !data.isEmpty else { return nil }
        let capacity = maxUnpackedSize + 1
        var output = Data(count: capacity)
        let written = output.withUnsafeMutableBytes { out in
            data.withUnsafeBytes { input in
                compression_decode_buffer(
                    out.bindMemory(to: UInt8.self).baseAddress!, capacity,
                    input.bindMemory(to: UInt8.self).baseAddress!, data.count, nil, COMPRESSION_ZLIB)
            }
        }
        guard written > 0, written <= maxUnpackedSize else { return nil }
        return output.prefix(written)
    }

    public var reportDate: Date? { ISO8601DateFormatter().date(from: date) }
    public var verdictValue: SummaryVerdict? { SummaryVerdict(rawValue: verdict) }

    /// Every check, worst first, then in the order the Mac runs them.
    public var results: [CheckResult] {
        let order = Dictionary(uniqueKeysWithValues: CheckCatalog.all.enumerated().map { ($1.id, $0) })
        return checks
            .map { CheckResult(info: CheckCatalog.info(for: $0.key), status: SummaryStatus(rawValue: $0.value) ?? .unverified) }
            .sorted { a, b in
                if a.status.severity != b.status.severity { return a.status.severity < b.status.severity }
                let (orderA, orderB) = (order[a.info.id] ?? .max, order[b.info.id] ?? .max)
                return orderA != orderB ? orderA < orderB : a.info.id < b.info.id
            }
    }
}

public enum SummaryStatus: String, CaseIterable, Codable, Sendable {
    case problem = "p"
    case attention = "a"
    case unverified = "u"
    case good = "g"

    public static let displayOrder: [SummaryStatus] = [.problem, .attention, .unverified, .good]

    public var severity: Int { Self.displayOrder.firstIndex(of: self) ?? 0 }

    public var heading: String {
        switch self {
        case .problem: "Problems"
        case .attention: "Needs attention"
        case .unverified: "Couldn't verify: check by hand"
        case .good: "Good"
        }
    }

    /// SF Symbol name, the same on Mac and iPhone.
    public var symbolName: String {
        switch self {
        case .problem: "xmark.octagon.fill"
        case .attention: "exclamationmark.triangle.fill"
        case .unverified: "questionmark.circle.fill"
        case .good: "checkmark.circle.fill"
        }
    }
}

public enum SummaryVerdict: String, Sendable {
    case redFlags, checkItems, noRedFlags

    /// Same wording as the Mac app (a test keeps them in step).
    public var headline: String {
        switch self {
        case .redFlags: "RED FLAGS FOUND. Don't pay until they're resolved."
        case .checkItems: "CHECK THE ITEMS BELOW before you pay."
        case .noRedFlags: "No red flags found. This is not a guarantee: finish the manual checks below."
        }
    }

    public var status: SummaryStatus {
        switch self {
        case .redFlags: .problem
        case .checkItems: .attention
        case .noRedFlags: .good
        }
    }
}

public struct CheckResult: Equatable, Sendable {
    public let info: CheckInfo
    public let status: SummaryStatus
}

extension Data {
    /// base64url without padding (RFC 4648 §5), safe in a URL fragment.
    func base64URLEncodedString() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    init?(base64URLEncoded text: String) {
        let allowed = Set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_")
        guard !text.isEmpty, text.allSatisfy(allowed.contains), text.count % 4 != 1 else { return nil }
        var base64 = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
        self.init(base64Encoded: base64)
    }
}
