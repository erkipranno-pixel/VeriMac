import Testing
@testable import VeriMacKit

@Suite("Security settings")
struct SecurityChecksTests {
    private func run(_ check: some Check, _ configure: (FakeRunner) -> Void, root: Bool = false) -> Finding? {
        let runner = FakeRunner()
        configure(runner)
        var files = FakeFiles()
        files.isRoot = root
        return check.run(in: makeContext(runner, files: files))
    }

    // MARK: System Integrity Protection

    @Test func sipOnIsGood() {
        let result = run(SIPCheck()) { $0.stub(Tool.csrutil, "status", output: "System Integrity Protection status: enabled.\n") }
        #expect(result?.status == .good)
    }

    @Test func sipOffIsAProblem() {
        let result = run(SIPCheck()) { $0.stub(Tool.csrutil, "status", output: "System Integrity Protection status: disabled.\n") }
        #expect(result?.status == .problem)
    }

    @Test func sipCustomConfigurationIsAProblem() {
        let result = run(SIPCheck()) {
            $0.stub(Tool.csrutil, "status", output: "System Integrity Protection status: unknown (Custom Configuration).\n")
        }
        #expect(result?.status == .problem)
    }

    @Test func sipUnreadableCannotBeVerified() {
        let result = run(SIPCheck()) { $0.stubFailure(Tool.csrutil, "status", error: "boom") }
        #expect(result?.status == .unverified)
    }

    // MARK: Sealed system volume

    @Test func sealedSystemIsGood() {
        let result = run(SealedSystemCheck()) {
            $0.stub(Tool.csrutil, "authenticated-root", "status", output: "Authenticated Root status: enabled\n")
        }
        #expect(result?.status == .good)
    }

    @Test func unsealedSystemIsAProblem() {
        let result = run(SealedSystemCheck()) {
            $0.stub(Tool.csrutil, "authenticated-root", "status", output: "Authenticated Root status: disabled\n")
        }
        #expect(result?.status == .problem)
    }

    @Test func sealUnreadableCannotBeVerified() {
        let result = run(SealedSystemCheck()) { $0.stubFailure(Tool.csrutil, "authenticated-root", "status") }
        #expect(result?.status == .unverified)
    }

    // MARK: Gatekeeper

    @Test func gatekeeperOnIsGood() {
        let result = run(GatekeeperCheck()) { $0.stub(Tool.spctl, "--status", output: "assessments enabled\n") }
        #expect(result?.status == .good)
    }

    @Test func gatekeeperOffNeedsAttention() {
        let result = run(GatekeeperCheck()) {
            $0.stubResult(Tool.spctl, "--status", result: CommandResult(exitCode: 1, stdout: "assessments disabled\n", stderr: ""))
        }
        #expect(result?.status == .attention)
    }

    @Test func gatekeeperUnreadableCannotBeVerified() {
        let result = run(GatekeeperCheck()) { $0.stubFailure(Tool.spctl, "--status") }
        #expect(result?.status == .unverified)
    }

    // MARK: Firmware password

    @Test func firmwarePasswordDoesNotApplyToAppleChips() {
        let result = run(FirmwarePasswordCheck(), { $0.stubAppleSilicon(true) }, root: true)
        #expect(result == nil)
    }

    @Test func firmwarePasswordNeedsAdminRights() {
        let result = run(FirmwarePasswordCheck()) { $0.stubAppleSilicon(false) }
        #expect(result?.status == .unverified)
        #expect(result?.advice?.contains("sudo") == true)
    }

    @Test func firmwarePasswordSetIsAProblem() {
        let result = run(FirmwarePasswordCheck(), {
            $0.stubAppleSilicon(false)
            $0.stub(Tool.firmwarepasswd, "-check", output: "Password Enabled: Yes\n")
        }, root: true)
        #expect(result?.status == .problem)
    }

    @Test func noFirmwarePasswordIsGood() {
        let result = run(FirmwarePasswordCheck(), {
            $0.stubAppleSilicon(false)
            $0.stub(Tool.firmwarepasswd, "-check", output: "Password Enabled: No\n")
        }, root: true)
        #expect(result?.status == .good)
    }
}
