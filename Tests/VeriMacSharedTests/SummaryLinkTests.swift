import Foundation
import Testing
@testable import VeriMacShared

private func summary(format: Int = 1, model: String? = "MacBook Pro (Mac14,10)", serial: String? = "C02ZK1ABMD6T",
                     checks: [String: String] = ["hardware.genuine": "g", "ownership.activationLock": "p"],
                     ports: Int? = 3) -> ReportSummary {
    ReportSummary(format: format, model: model, macOSVersion: "27.2", date: "2027-01-15T08:00:00Z",
                  serialNumber: serial, verdict: "redFlags", checks: checks, testedPorts: ports)
}

/// The QR code is a link to the web reader. The result rides after "#", which browsers never send to a server.
@Suite("Summary link for the web reader")
struct SummaryLinkTests {
    @Test func pointsAtTheWebReaderWithThePackedResultAfterTheHash() throws {
        let link = summary().link().absoluteString
        #expect(link.hasPrefix("https://erkipranno-pixel.github.io/VeriMac/#r="))
        let packed = try #require(link.components(separatedBy: "#r=").last)
        #expect(!packed.isEmpty)
        #expect(packed.unicodeScalars.allSatisfy { CharacterSet(charactersIn: "-_").contains($0)
            || ($0.isASCII && CharacterSet.alphanumerics.contains($0)) })
        #expect(!link.contains("C02ZK1ABMD6T"))
    }

    @Test func roundTrips() {
        let original = summary(serial: nil, ports: nil)
        #expect(ReportSummary.read(original.link().absoluteString) == .report(original))
        #expect(ReportSummary.read("  \(summary().link().absoluteString)\n") == .report(summary()))
    }

    @Test func readsLinksToAnotherCopyOfTheReader() throws {
        let base = try #require(URL(string: "https://example.org/reader/"))
        let link = summary().link(base: base).absoluteString
        #expect(link.hasPrefix("https://example.org/reader/#r="))
        #expect(ReportSummary.read(link) == .report(summary()))
    }

    @Test func staysShortForAnEasyQRCode() {
        let everyCheck = Dictionary(uniqueKeysWithValues: CheckCatalog.all.map { ($0.id, "a") })
        #expect(summary(checks: everyCheck, ports: 4).link().absoluteString.count < 500)
    }

    @Test func aNewerFormatInsideALinkAsksForAnUpdate() {
        #expect(ReportSummary.read(summary(format: 2).link().absoluteString) == .newerFormat)
    }

    @Test func damagedOrForeignLinksAreNotReports() {
        let good = summary().link().absoluteString
        for text in [
            String(good.dropLast(12)),                                  // cut off
            "https://erkipranno-pixel.github.io/VeriMac/#r=",           // empty
            "https://erkipranno-pixel.github.io/VeriMac/#r=!!!!",       // not base64
            "https://erkipranno-pixel.github.io/VeriMac/#r=SGVsbG8gd29ybGQ", // base64, not packed JSON
            "https://erkipranno-pixel.github.io/VeriMac/",              // no result
            good.replacingOccurrences(of: "#r=", with: "#x="),          // wrong key
            good.replacingOccurrences(of: "https://", with: "http://"), // not https
        ] {
            #expect(ReportSummary.read(text) == .notAReport, "\(text)")
        }
    }

    @Test func refusesDataThatUnpacksTooLarge() {
        let link = summary(model: String(repeating: "a", count: 100_000)).link().absoluteString
        #expect(link.count < 1_000)  // small link, huge content
        #expect(ReportSummary.read(link) == .notAReport)
    }

    @Test func refusesOverlongText() {
        #expect(ReportSummary.read(String(repeating: "a", count: 5_000)) == .notAReport)
    }
}

@Suite("Checklist wording shared with the web reader")
struct ChecklistWordingTests {
    @Test func templateHasEveryItemInOrder() {
        #expect(ManualChecklist.template.map(\.id) == ManualChecklist.items(for: summary()).map(\.id))
    }

    @Test func serialAndPortsAreFilledInFromTheSharedWording() {
        let items = ManualChecklist.items(for: summary(serial: "$&{count}", ports: 2))
        #expect(items.first { $0.id == "serial" }?.detail
            == ManualChecklist.Wording.serialKnown.replacingOccurrences(of: "{serial}", with: "$&{count}"))
        #expect(items.first { $0.id == "ports" }?.detail
            == ManualChecklist.Wording.portsSome.replacingOccurrences(of: "{count}", with: "2"))
    }

    @Test func portsTextSaysPhoneNotIPhone() {
        #expect(ManualChecklist.Wording.portsNotTested.contains("your phone"))
    }
}
