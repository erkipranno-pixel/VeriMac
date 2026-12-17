import Foundation
import Testing
@testable import VeriMacShared

/// The web reader (web/) gets its wording and its test cases from the Swift code, so the Mac, the iPhone app and
/// the web page can't drift apart. These tests fail when the files are out of date. To regenerate them:
///   VERIMAC_UPDATE_WEB=1 ./scripts/test.sh --filter WebReaderData
@Suite("Web reader data")
struct WebReaderDataTests {
    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    @Test func catalogIsUpToDate() throws {
        try check(WebReaderData.catalogScript(), at: "web/js/catalog.js")
    }

    @Test func testCasesAreUpToDate() throws {
        try check(WebReaderData.testCases(), at: "web/tests/cases.json")
    }

    private func check(_ expected: String, at path: String) throws {
        let url = Self.root.appendingPathComponent(path)
        if ProcessInfo.processInfo.environment["VERIMAC_UPDATE_WEB"] == "1" {
            try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
            try expected.write(to: url, atomically: true, encoding: .utf8)
            return
        }
        let actual = try? String(contentsOf: url, encoding: .utf8)
        #expect(actual == expected,
                "\(path) is out of date. Run: VERIMAC_UPDATE_WEB=1 ./scripts/test.sh --filter WebReaderData")
    }
}

/// Builds the two generated files.
enum WebReaderData {
    static func catalogScript() throws -> String {
        let catalog: [String: Any] = [
            "formatVersion": ReportSummary.formatVersion,
            "checkCoverageURL": CheckCatalog.checkCoverageURL.absoluteString,
            "checks": CheckCatalog.all.map { ["id": $0.id, "title": $0.title, "about": $0.about, "action": $0.action] },
            "unknownCheck": {
                let info = CheckCatalog.info(for: "")
                return ["about": info.about, "action": info.action]
            }(),
            "statuses": SummaryStatus.displayOrder.map { ["code": $0.rawValue, "heading": $0.heading] },
            "verdicts": Dictionary(uniqueKeysWithValues: [SummaryVerdict.redFlags, .checkItems, .noRedFlags].map {
                ($0.rawValue, ["headline": $0.headline, "status": $0.status.rawValue])
            }),
            "checklist": ManualChecklist.template.map { ["id": $0.id, "title": $0.title, "detail": $0.detail] },
            "checklistWording": [
                "serialKnown": ManualChecklist.Wording.serialKnown,
                "serialUnknown": ManualChecklist.Wording.serialUnknown,
                "portsNotTested": ManualChecklist.Wording.portsNotTested,
                "portsNone": ManualChecklist.Wording.portsNone,
                "portsOne": ManualChecklist.Wording.portsOne,
                "portsSome": ManualChecklist.Wording.portsSome,
            ],
        ]
        return "// Generated from the Swift code by Tests/VeriMacSharedTests/WebReaderDataTests.swift. Don't edit by hand:\n"
            + "// run VERIMAC_UPDATE_WEB=1 ./scripts/test.sh --filter WebReaderData\n"
            + "export const catalog = \(try json(catalog));\n"
    }

    static func testCases() throws -> String {
        let reports: [(String, ReportSummary)] = [
            ("red flags", ReportSummary(
                format: 1, model: "MacBook Pro (Mac14,10)", macOSVersion: "27.2", date: "2027-01-15T08:00:00Z",
                serialNumber: "C02ZK1ABMD6T", verdict: "redFlags",
                checks: ["hardware.genuine": "g", "ownership.activationLock": "p", "hardware.battery": "a",
                         "hardware.identity": "u"],
                testedPorts: 3)),
            ("unknown checks and statuses, no serial", ReportSummary(
                format: 1, model: nil, macOSVersion: nil, date: "2027-02-01T12:30:00Z", serialNumber: nil,
                verdict: "checkItems", checks: ["future.check": "g", "security.sip": "x", "hardware.battery": "g"],
                testedPorts: 1)),
            ("all good", ReportSummary(
                format: 1, model: "MacBook Air (Mac15,12)", macOSVersion: "27.1", date: "2027-03-10T09:00:00Z",
                serialNumber: "ABC123DEF4", verdict: "noRedFlags",
                checks: Dictionary(uniqueKeysWithValues: CheckCatalog.all.map { ($0.id, "g") }), testedPorts: 0)),
            ("ports not tested, unknown verdict", ReportSummary(
                format: 1, model: "iMac (iMac21,1)", macOSVersion: "26.0", date: "2027-04-01T18:00:00Z",
                serialNumber: "K7Q2X9LMNP", verdict: "somethingNew", checks: ["ownership.mdm": "a"], testedPorts: nil)),
            ("hostile text", ReportSummary(
                format: 1, model: "<img src=x onerror=alert(1)>", macOSVersion: "\"><script>alert(2)</script>",
                date: "2027-05-05T05:05:05Z", serialNumber: "$&{count}</b>", verdict: "redFlags",
                checks: ["<b>bold</b>": "p", "ownership.mdm": "<i>"], testedPorts: 2)),
        ]
        let cases: [String: Any] = [
            "reports": reports.map { name, summary in
                [
                    "name": name,
                    "link": summary.link().absoluteString,
                    "summary": [
                        "v": summary.format, "m": summary.model ?? NSNull(), "os": summary.macOSVersion ?? NSNull(),
                        "d": summary.date, "sn": summary.serialNumber ?? NSNull(), "r": summary.verdict,
                        "c": summary.checks, "p": summary.testedPorts ?? NSNull(),
                    ] as [String: Any],
                    "results": summary.results.map { ["id": $0.info.id, "status": $0.status.rawValue] },
                    "checklist": ManualChecklist.items(for: summary).map {
                        ["id": $0.id, "title": $0.title, "detail": $0.detail]
                    },
                ] as [String: Any]
            },
            "newerFormatLink": ReportSummary(
                format: 2, model: "MacBook Pro", macOSVersion: "28.0", date: "2028-01-01T00:00:00Z",
                serialNumber: nil, verdict: "noRedFlags", checks: [:], testedPorts: nil).link().absoluteString,
            "tooLargeLink": ReportSummary(
                format: 1, model: String(repeating: "a", count: 100_000), macOSVersion: nil,
                date: "2027-01-01T00:00:00Z", serialNumber: nil, verdict: "noRedFlags", checks: [:],
                testedPorts: nil).link().absoluteString,
        ]
        return try json(cases) + "\n"
    }

    private static func json(_ value: Any) throws -> String {
        let data = try JSONSerialization.data(
            withJSONObject: value, options: [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes])
        return String(decoding: data, as: UTF8.self)
    }
}
