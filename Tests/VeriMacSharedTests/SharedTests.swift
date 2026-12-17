#if canImport(AppKit)
import AppKit
#endif
import Foundation
import VeriMacKit
import Testing
@testable import VeriMacShared

private func summary(
    checks: [String: String] = ["hardware.genuine": "g", "ownership.activationLock": "p", "hardware.battery": "a",
                                "hardware.identity": "u"],
    serial: String? = "C02ZK1ABMD6T", ports: Int? = 3, verdict: String = "redFlags"
) -> ReportSummary {
    ReportSummary(format: 1, model: "MacBook Pro (Mac14,10)", macOSVersion: "27.2", date: "2027-01-15T08:00:00Z",
                  serialNumber: serial, verdict: verdict, checks: checks, testedPorts: ports)
}

@Suite("Reading a scanned QR code")
struct ScanReadingTests {
    @Test func readsTheMacAppsQRText() throws {
        let text = #"{"c":{"hardware.genuine":"g"},"d":"2027-01-15T08:00:00Z","m":"MacBook Pro","os":"27.2","p":2,"r":"noRedFlags","sn":"ABC123DEF4","v":1}"#
        guard case .report(let report) = ReportSummary.read("  \(text)\n") else { Issue.record("not read"); return }
        #expect(report.model == "MacBook Pro")
        #expect(report.testedPorts == 2)
        #expect(report.reportDate == Date(timeIntervalSince1970: 1_800_000_000))
    }

    @Test func aNewerFormatIsRecognizedAsSuch() {
        #expect(ReportSummary.read(#"{"v":2,"something":"new"}"#) == .newerFormat)
    }

    @Test func otherCodesAreNotReports() {
        #expect(ReportSummary.read("https://example.com") == .notAReport)
        #expect(ReportSummary.read(#"{"v":1}"#) == .notAReport)
        #expect(ReportSummary.read("") == .notAReport)
    }
}

@Suite("Check catalog")
struct CheckCatalogTests {
    @Test func coversEveryMacCheckInTheMacsOrderWithTheSameTitles() {
        #expect(CheckCatalog.all.map(\.id) == Scanner.defaultChecks.map(\.id))
        #expect(CheckCatalog.all.map(\.title) == Scanner.defaultChecks.map(\.title))
    }

    @Test func everyCheckExplainsItselfAndWhatToDo() {
        for info in CheckCatalog.all {
            #expect(!info.about.isEmpty, "\(info.id)")
            #expect(!info.action.isEmpty, "\(info.id)")
        }
    }

    @Test func unknownChecksFromANewerMacAppStillShow() {
        let info = CheckCatalog.info(for: "future.check")
        #expect(info.title == "future.check")
        #expect(info.action.contains("Mac"))
    }

    @Test func resultsAreSortedWorstFirstThenInTheMacsOrder() {
        let results = summary().results
        #expect(results.map(\.info.id) == ["ownership.activationLock", "hardware.battery", "hardware.identity",
                                           "hardware.genuine"])
        #expect(results.map(\.status) == [.problem, .attention, .unverified, .good])
    }

    @Test func checksWithTheSameResultKeepTheMacsOrderAndUnknownOnesGoLast() {
        let checks = ["hardware.battery": "g", "zeta.future": "g", "hardware.genuine": "g", "alpha.future": "g",
                      "security.sip": "g"]
        #expect(summary(checks: checks).results.map(\.info.id)
                == ["hardware.genuine", "security.sip", "hardware.battery", "alpha.future", "zeta.future"])
    }

    @Test func anUnknownStatusCodeIsNeverShownAsGood() {
        #expect(summary(checks: ["hardware.genuine": "x"]).results.map(\.status) == [.unverified])
    }
}

@Suite("Shared wording")
struct SharedWordingTests {
    @Test func verdictHeadlinesMatchTheMacApp() {
        for verdict in [Verdict.redFlags, .checkItems, .noRedFlags] {
            #expect(SummaryVerdict(rawValue: verdict.rawValue)?.headline == verdict.headline)
        }
        #expect(summary(verdict: "redFlags").verdictValue == .redFlags)
        #expect(summary(verdict: "unheardOf").verdictValue == nil)
    }

    @Test func statusesMatchTheMacAppsOrder() {
        #expect(SummaryStatus.displayOrder == [.problem, .attention, .unverified, .good])
        #expect(SummaryStatus.allCases.map(\.rawValue).sorted() == ["a", "g", "p", "u"])
    }

    @Test func everyStatusHasItsSectionHeading() {
        #expect(SummaryStatus.displayOrder.map(\.heading)
                == ["Problems", "Needs attention", "Couldn't verify: check by hand", "Good"])
    }

    @Test func everyStatusIconIsARealSystemSymbol() {
        let names = SummaryStatus.displayOrder.map(\.symbolName)
        #expect(Set(names).count == names.count)
        #if canImport(AppKit)
        for name in names {
            #expect(NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil, "\(name)")
        }
        #endif
    }

    @Test func aVerdictTakesTheLookOfItsWorstKindOfResult() {
        #expect(SummaryVerdict.redFlags.status == .problem)
        #expect(SummaryVerdict.checkItems.status == .attention)
        #expect(SummaryVerdict.noRedFlags.status == .good)
    }
}

@Suite("Manual checklist")
struct ManualChecklistTests {
    @Test func includesTheSerialToCompare() {
        let serial = ManualChecklist.items(for: summary()).first { $0.id == "serial" }
        #expect(serial?.detail.contains("C02ZK1ABMD6T") == true)
        let noSerial = ManualChecklist.items(for: summary(serial: nil)).first { $0.id == "serial" }
        #expect(noSerial?.detail.contains("About This Mac") == true)
    }

    @Test func portsItemReflectsThePortTest() {
        func ports(_ count: Int?) -> String {
            ManualChecklist.items(for: summary(ports: count)).first { $0.id == "ports" }?.detail ?? ""
        }
        #expect(ports(3).contains("3 working ports"))
        #expect(ports(1).contains("1 working port."))
        #expect(ports(0).contains("found none"))
        #expect(ports(nil).contains("Test USB ports"))
    }

    @Test func idsAreUniqueAndSetupComesFirst() {
        let ids = ManualChecklist.items(for: summary()).map(\.id)
        #expect(Set(ids).count == ids.count)
        #expect(ids.first == "setup")
        #expect(ids.count >= 8)
    }
}

@Suite("Checked Macs on the iPhone")
struct CheckedMacListTests {
    let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func newestFirstAndTheSameScanIsNotSavedTwice() {
        var list = CheckedMacList()
        let first = list.add(summary(), at: now)
        let again = list.add(summary(), at: now.addingTimeInterval(60))
        #expect(first == again)
        let rescan = list.add(summary(ports: 4), at: now.addingTimeInterval(120))
        #expect(list.macs.map(\.id) == [rescan, first])
    }

    @Test func tracksManualChecksAndNotes() throws {
        var list = CheckedMacList()
        let id = list.add(summary(), at: now)
        list.toggle("keyboard", for: id)
        list.toggle("serial", for: id)
        list.toggle("serial", for: id)
        list.setNote("Seller asked 900", for: id)
        let mac = try #require(list.mac(id))
        #expect(mac.doneChecks == ["keyboard"])
        #expect(mac.manualProgress.done == 1)
        #expect(mac.manualProgress.total == ManualChecklist.items(for: summary()).count)
        #expect(mac.note == "Seller asked 900")
    }

    @Test func removes() {
        var list = CheckedMacList()
        let id = list.add(summary(), at: now)
        list.remove(id)
        #expect(list.macs.isEmpty)
    }

    @Test func savesAndLoads() throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: folder) }
        let url = folder.appendingPathComponent("checked-macs.json")
        #expect(try CheckedMacList.load(from: url) == CheckedMacList())  // nothing saved yet

        var list = CheckedMacList()
        let id = list.add(summary(), at: now)
        list.toggle("camera", for: id)
        try list.save(to: url)
        #expect(try CheckedMacList.load(from: url) == list)
    }
}
