import Testing
@testable import VeriMacKit

@Suite("Activation Lock")
struct ActivationLockCheckTests {
    private func runner(lock: String?) -> FakeRunner {
        let runner = FakeRunner()
        let hardware = lock.map { Fixtures.hardware(Fixtures.appleSiliconHardware, set: ["activation_lock_status": $0]) }
            ?? Fixtures.hardware(Fixtures.appleSiliconHardware, remove: ["activation_lock_status"])
        runner.stubHardware(hardware)
        runner.stubAppleID(Fixtures.noAppleIDPlist)
        return runner
    }

    private func finding(_ runner: FakeRunner) throws -> Finding {
        try #require(ActivationLockCheck().run(in: makeContext(runner)))
    }

    @Test func lockOffIsGood() throws {
        #expect(try finding(runner(lock: "activation_lock_disabled")).status == .good)
    }

    @Test func lockOnWithNobodySignedInHereIsAProblem() throws {
        let result = try finding(runner(lock: "activation_lock_enabled"))
        #expect(result.status == .problem)
        #expect(result.advice != nil)
    }

    @Test func lockOnWithFindMyOnThisAccountNeedsAttention() throws {
        let runner = runner(lock: "activation_lock_enabled")
        runner.stubAppleID(Fixtures.appleIDPlist(email: "jane.doe@example.com", findMy: true))
        let result = try finding(runner)
        #expect(result.status == .attention)
        #expect(result.summary.contains("ja•••@example.com"))
        #expect(!result.summary.contains("jane.doe"))
    }

    @Test func missingStatusCannotBeVerified() throws {
        #expect(try finding(runner(lock: nil)).status == .unverified)
    }

    @Test func unreadableHardwareInfoCannotBeVerified() throws {
        let runner = FakeRunner()
        runner.stubFailure(Tool.systemProfiler, "-json", "SPHardwareDataType", error: "boom")
        #expect(try finding(runner).status == .unverified)
    }
}

@Suite("Company management (MDM)")
struct MDMEnrollmentCheckTests {
    private func finding(_ result: CommandResult) throws -> Finding {
        let runner = FakeRunner()
        runner.stubResult(Tool.profiles, "status", "-type", "enrollment", result: result)
        return try #require(MDMEnrollmentCheck().run(in: makeContext(runner)))
    }

    @Test func notEnrolledIsGood() throws {
        let result = try finding(.success("Enrolled via DEP: No\nMDM enrollment: No\n"))
        #expect(result.status == .good)
    }

    @Test func automatedEnrollmentIsAProblem() throws {
        let result = try finding(.success("Enrolled via DEP: Yes\nMDM enrollment: Yes (User Approved)\n"))
        #expect(result.status == .problem)
        #expect(result.summary.lowercased().contains("organization"))
    }

    @Test func manualEnrollmentIsAProblem() throws {
        let result = try finding(.success("Enrolled via DEP: No\nMDM enrollment: Yes\n"))
        #expect(result.status == .problem)
    }

    @Test func failureCannotBeVerified() throws {
        #expect(try finding(.failure("profiles: error", code: 1)).status == .unverified)
    }

    @Test func unexpectedOutputCannotBeVerified() throws {
        #expect(try finding(.success("Something new from Apple\n")).status == .unverified)
    }
}

@Suite("Claimed by an organization")
struct OrganizationClaimCheckTests {
    private func finding(_ result: CommandResult?, root: Bool = true) throws -> Finding {
        let runner = FakeRunner()
        if let result {
            runner.stubResult(Tool.profiles, "show", "-type", "enrollment", result: result)
        }
        var files = FakeFiles()
        files.isRoot = root
        return try #require(OrganizationClaimCheck().run(in: makeContext(runner, files: files)))
    }

    @Test func needsAdminRights() throws {
        let result = try finding(nil, root: false)
        #expect(result.status == .unverified)
        #expect(result.advice?.contains("sudo") == true)
    }

    @Test func notClaimedIsGood() throws {
        let result = try finding(CommandResult(
            exitCode: 1, stdout: "",
            stderr: "Error fetching Device Enrollment configuration: Client is not DEP enabled."))
        #expect(result.status == .good)
    }

    @Test func emptyConfigurationIsGood() throws {
        let result = try finding(.success("Device Enrollment configuration:\n(null)\n"))
        #expect(result.status == .good)
    }

    @Test func claimedMacShowsTheOrganization() throws {
        let result = try finding(.success("""
            Device Enrollment configuration:
            {
                AwaitDeviceConfigured = 0;
                ConfigurationURL = "https://mdm.example.com/enroll";
                IsMDMUnremovable = 1;
                IsMandatory = 1;
                OrganizationName = "Acme Corp";
            }
            """))
        #expect(result.status == .problem)
        #expect(result.summary.contains("Acme Corp"))
    }

    @Test func unexpectedOutputCannotBeVerified() throws {
        let result = try finding(.failure("Request too many times. Try again later.", code: 1))
        #expect(result.status == .unverified)
    }
}

@Suite("Apple ID on this account")
struct AppleIDCheckTests {
    private func finding(_ configure: (FakeRunner) -> Void, redact: Bool = false) throws -> Finding {
        let runner = FakeRunner()
        configure(runner)
        return try #require(AppleIDCheck().run(in: makeContext(runner, redact: redact)))
    }

    @Test func noAccountIsGood() throws {
        #expect(try finding { $0.stubAppleID(Fixtures.noAppleIDPlist) }.status == .good)
    }

    @Test func noICloudSettingsAtAllIsGood() throws {
        #expect(try finding { $0.stubNoAppleIDDomain() }.status == .good)
    }

    @Test func unreadableSettingsCannotBeVerified() throws {
        let result = try finding {
            $0.stubFailure(Tool.defaults, "export", "\(FakeFiles.defaultHome)/Library/Preferences/MobileMeAccounts", "-",
                           error: "Operation not permitted")
        }
        #expect(result.status == .unverified)
    }

    @Test func signedInWithFindMyNeedsAttention() throws {
        let result = try finding { $0.stubAppleID(Fixtures.appleIDPlist(email: "jane.doe@example.com", findMy: true)) }
        #expect(result.status == .attention)
        #expect(result.summary.contains("ja•••@example.com"))
        #expect(result.details.contains { $0.contains("Find My") })
    }

    @Test func managedAppleIDIsAProblem() throws {
        let result = try finding {
            $0.stubAppleID(Fixtures.appleIDPlist(email: "it@acme.example", findMy: false, managed: true))
        }
        #expect(result.status == .problem)
    }

    @Test func redactionHidesTheEmail() throws {
        let result = try finding(
            { $0.stubAppleID(Fixtures.appleIDPlist(email: "jane.doe@example.com", findMy: true)) },
            redact: true)
        #expect(!result.summary.contains("example.com"))
        #expect(result.summary.contains("•••@•••"))
    }
}

@Suite("User accounts")
struct UserAccountsCheckTests {
    private let systemUsers = "_amavisd 83\n_appleevents 55\ndaemon 1\nnobody -2\nroot 0\n"

    private func finding(_ users: String, redact: Bool = false) throws -> Finding {
        let runner = FakeRunner()
        runner.stub(Tool.dscl, ".", "-list", "/Users", "UniqueID", output: systemUsers + users)
        return try #require(UserAccountsCheck().run(in: makeContext(runner, redact: redact)))
    }

    @Test func singleAccountIsGood() throws {
        #expect(try finding("buyer 501\n").status == .good)
    }

    @Test func guestAccountIsIgnored() throws {
        #expect(try finding("Guest 201\nbuyer 501\n").status == .good)
    }

    @Test func extraAccountsNeedAttention() throws {
        let result = try finding("buyer 501\nseller 502\n")
        #expect(result.status == .attention)
        #expect(result.details.contains { $0.contains("seller") })
    }

    @Test func hiddenAccountIsAProblem() throws {
        let result = try finding("mdmadmin 499\nbuyer 501\n")
        #expect(result.status == .problem)
        #expect(result.details.contains { $0.contains("mdmadmin") })
    }

    @Test func redactionHidesAccountNames() throws {
        let result = try finding("buyer 501\nseller 502\n", redact: true)
        #expect(!result.details.joined().contains("seller"))
    }

    @Test func failureCannotBeVerified() throws {
        let runner = FakeRunner()
        runner.stubFailure(Tool.dscl, ".", "-list", "/Users", "UniqueID", error: "boom")
        let result = try #require(UserAccountsCheck().run(in: makeContext(runner)))
        #expect(result.status == .unverified)
    }
}
