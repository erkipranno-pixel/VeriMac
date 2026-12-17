import Testing
@testable import VeriMacKit

/// The app runs on a stranger's Mac: the buyer needs the serial number, not the seller's names or Apple ID.
@Suite("Hiding the seller's personal data")
struct HidePeopleTests {
    private let systemUsers = "_amavisd 83\ndaemon 1\nnobody -2\nroot 0\n"
    private let hidden = ScanOptions(hidePeople: true)

    @Test func accountNamesAreMasked() throws {
        let runner = FakeRunner()
        runner.stub(Tool.dscl, ".", "-list", "/Users", "UniqueID", output: systemUsers + "buyer 501\nseller 502\n")
        let result = try #require(UserAccountsCheck().run(in: makeContext(runner, options: hidden)))
        let text = result.details.joined(separator: "\n")
        #expect(!text.contains("seller") && !text.contains("buyer"))
        #expect(text.contains("s•••"))
        #expect(result.status == .attention)
    }

    @Test func hiddenAccountNamesAreMasked() throws {
        let runner = FakeRunner()
        runner.stub(Tool.dscl, ".", "-list", "/Users", "UniqueID", output: systemUsers + "mdmadmin 499\nbuyer 501\n")
        let result = try #require(UserAccountsCheck().run(in: makeContext(runner, options: hidden)))
        #expect(!result.details.joined().contains("mdmadmin"))
        #expect(result.status == .problem)
    }

    @Test func theAppleIDIsFullyMasked() throws {
        let runner = FakeRunner()
        runner.stubAppleID(Fixtures.appleIDPlist(email: "jane.doe@example.com", findMy: true))
        let result = try #require(AppleIDCheck().run(in: makeContext(runner, options: hidden)))
        let text = ([result.summary] + result.details).joined(separator: "\n")
        #expect(!text.contains("ja•••") && !text.contains("example.com"))
        #expect(result.status == .attention)
    }

    @Test func theSerialNumberIsKept() throws {
        let runner = FakeRunner()
        runner.stubHardware(Fixtures.intelHardware)
        let result = try #require(IdentityCheck().run(in: makeContext(runner, options: hidden)))
        #expect(result.summary.contains("C02ZK1ABMD6T"))
        #expect(Scanner.scan(makeContext(runner, options: hidden), checks: []).serialNumber == "C02ZK1ABMD6T")
    }

    @Test func theCommandLineToolStillShowsEverythingByDefault() {
        #expect(!ScanOptions().hidePeople)
        #expect(!ScanOptions().masksPeople)
        #expect(ScanOptions(redact: true).masksPeople)
    }
}
