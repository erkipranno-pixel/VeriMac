import Testing
@testable import VeriMacKit

@Suite("Configuration profiles")
struct ConfigurationProfilesCheckTests {
    private func finding(_ items: [[String: Any]]?) throws -> Finding {
        let runner = FakeRunner()
        if let items {
            runner.stub(Tool.systemProfiler, "-json", "SPConfigurationProfileDataType",
                        output: Fixtures.profiler("SPConfigurationProfileDataType", items))
        } else {
            runner.stubFailure(Tool.systemProfiler, "-json", "SPConfigurationProfileDataType", error: "boom")
        }
        return try #require(ConfigurationProfilesCheck().run(in: makeContext(runner)))
    }

    @Test func noProfilesIsGood() throws {
        #expect(try finding([]).status == .good)
    }

    @Test func installedProfileNeedsAttention() throws {
        let result = try finding([[
            "_name": "spconfigprofile_device_profiles",
            "_items": [[
                "_name": "Office Wi-Fi",
                "spconfigprofile_organization": "Acme Corp",
                "_items": [["_name": "com.apple.wifi.managed"]],
            ]],
        ]])
        #expect(result.status == .attention)
        #expect(result.details.contains { $0.contains("Office Wi-Fi") && $0.contains("Acme Corp") })
    }

    @Test func managementProfileIsAProblem() throws {
        let result = try finding([[
            "_name": "spconfigprofile_device_profiles",
            "_items": [[
                "_name": "MDM Profile",
                "_items": [["_name": "com.apple.mdm"]],
            ]],
        ]])
        #expect(result.status == .problem)
    }

    @Test func unfamiliarLayoutStillNeedsAttention() throws {
        let result = try finding([["something": "new"]])
        #expect(result.status == .attention)
    }

    @Test func failureCannotBeVerified() throws {
        #expect(try finding(nil).status == .unverified)
    }
}

@Suite("Remote access")
struct RemoteAccessCheckTests {
    private func runner(
        netstat: String = Fixtures.quietNetstat,
        processes: String = Fixtures.appleProcesses
    ) -> FakeRunner {
        let runner = FakeRunner()
        runner.stub(Tool.netstat, "-an", "-p", "tcp", output: netstat)
        runner.stub(Tool.ps, "-axo", "comm=", output: processes)
        return runner
    }

    private func finding(_ runner: FakeRunner, apps: [String] = ["Safari.app", "Pages.app"]) throws -> Finding {
        let files = FakeFiles(directories: [
            "/Applications": apps,
            "\(FakeFiles.defaultHome)/Applications": [],
        ])
        return try #require(RemoteAccessCheck().run(in: makeContext(runner, files: files)))
    }

    @Test func nothingFoundIsGood() throws {
        #expect(try finding(runner()).status == .good)
    }

    @Test func runningRemoteControlAppIsAProblem() throws {
        let processes = Fixtures.appleProcesses + "\n/Applications/TeamViewer.app/Contents/MacOS/TeamViewer\n"
        let result = try finding(runner(processes: processes))
        #expect(result.status == .problem)
        #expect(result.details.contains { $0.contains("TeamViewer") })
    }

    @Test func runningManagementAgentIsAProblem() throws {
        let processes = Fixtures.appleProcesses + "\n/usr/local/jamf/bin/jamf\n"
        let result = try finding(runner(processes: processes))
        #expect(result.status == .problem)
        #expect(result.details.contains { $0.contains("Jamf") })
    }

    @Test func appleSystemProcessesAreNotMistakenForRemoteTools() throws {
        // Apple's Spotlight helper "parsecd" must not be confused with the Parsec remote-desktop app.
        let result = try finding(runner(processes: "/System/Library/PrivateFrameworks/CoreParsec.framework/parsecd\n"))
        #expect(result.status == .good)
    }

    @Test func remoteLoginNeedsAttention() throws {
        let netstat = Fixtures.quietNetstat + "\ntcp4       0      0  *.22                   *.*                    LISTEN\n"
        let result = try finding(runner(netstat: netstat))
        #expect(result.status == .attention)
        #expect(result.details.contains { $0.contains("Remote Login") })
    }

    @Test func screenSharingNeedsAttention() throws {
        let netstat = Fixtures.quietNetstat + "\ntcp6       0      0  *.5900                 *.*                    LISTEN\n"
        let result = try finding(runner(netstat: netstat))
        #expect(result.status == .attention)
        #expect(result.details.contains { $0.contains("Screen Sharing") })
    }

    @Test func installedButNotRunningAppNeedsAttention() throws {
        let result = try finding(runner(), apps: ["Safari.app", "AnyDesk.app"])
        #expect(result.status == .attention)
        #expect(result.details.contains { $0.contains("AnyDesk") })
    }

    @Test func toolsThatCannotRunCannotBeVerified() throws {
        let runner = FakeRunner()
        runner.stubFailure(Tool.netstat, "-an", "-p", "tcp", error: "boom")
        runner.stubFailure(Tool.ps, "-axo", "comm=", error: "boom")
        let result = try #require(RemoteAccessCheck().run(in: makeContext(runner, files: FakeFiles())))
        #expect(result.status == .unverified)
    }
}

@Suite("Background services")
struct BackgroundItemsCheckTests {
    private func finding(daemons: [String]? = [], agents: [String]? = [], userAgents: [String]? = []) throws -> Finding {
        var directories: [String: [String]] = [:]
        directories["/Library/LaunchDaemons"] = daemons
        directories["/Library/LaunchAgents"] = agents
        directories["\(FakeFiles.defaultHome)/Library/LaunchAgents"] = userAgents
        let files = FakeFiles(directories: directories)
        return try #require(BackgroundItemsCheck().run(in: makeContext(FakeRunner(), files: files)))
    }

    @Test func noneIsGood() throws {
        #expect(try finding().status == .good)
    }

    @Test func thirdPartyServicesNeedAttention() throws {
        let result = try finding(agents: ["com.google.keystone.agent.plist"])
        #expect(result.status == .attention)
        #expect(result.details.contains { $0.contains("com.google.keystone.agent") })
    }

    @Test func remoteControlServiceIsAProblem() throws {
        let result = try finding(daemons: ["com.teamviewer.service.plist"])
        #expect(result.status == .problem)
        #expect(result.details.contains { $0.contains("TeamViewer") })
    }

    @Test func nonPlistFilesAreIgnored() throws {
        #expect(try finding(daemons: [".DS_Store"]).status == .good)
    }

    @Test func unreadableFoldersCannotBeVerified() throws {
        #expect(try finding(daemons: nil, agents: nil, userAgents: nil).status == .unverified)
    }
}
