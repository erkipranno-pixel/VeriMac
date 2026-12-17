import Testing
@testable import VeriMacKit

@Suite("Real Apple hardware")
struct GenuineHardwareCheckTests {
    private func cleanAppleSilicon() -> FakeRunner {
        let runner = FakeRunner()
        runner.stubAppleSilicon(true)
        runner.stubHardware(Fixtures.appleSiliconHardware)
        runner.stubFailure(Tool.sysctl, "-n", "machdep.cpu.vendor", error: "sysctl: unknown oid")
        runner.stub(Tool.kmutil, "showloaded", "--list-only", output: Fixtures.appleOnlyKexts)
        runner.stubFailure(Tool.nvram, Fixtures.openCoreVariable, error: "data was not found")
        runner.stubFailure(Tool.nvram, "boot-args", error: "data was not found")
        runner.stub(Tool.systemProfiler, "-json", "SPiBridgeDataType",
                    output: Fixtures.profiler("SPiBridgeDataType", []))
        return runner
    }

    private func cleanIntel(securityChip: String? = "Apple T2 Security Chip") -> FakeRunner {
        let runner = cleanAppleSilicon()
        runner.stubAppleSilicon(false)
        runner.stubHardware(Fixtures.intelHardware)
        runner.stub(Tool.sysctl, "-n", "machdep.cpu.vendor", output: "GenuineIntel\n")
        let bridgeItems: [[String: Any]] = securityChip.map {
            [["_name": "Controller Information", "ibridge_model_name": $0]]
        } ?? []
        runner.stub(Tool.systemProfiler, "-json", "SPiBridgeDataType",
                    output: Fixtures.profiler("SPiBridgeDataType", bridgeItems))
        return runner
    }

    private func finding(_ runner: FakeRunner) throws -> Finding {
        try #require(GenuineHardwareCheck().run(in: makeContext(runner)))
    }

    @Test func appleChipIsGood() throws {
        let result = try finding(cleanAppleSilicon())
        #expect(result.status == .good)
        #expect(result.summary.contains("Apple M2"))
    }

    @Test func intelWithT2ChipIsGood() throws {
        let result = try finding(cleanIntel())
        #expect(result.status == .good)
        #expect(result.summary.contains("T2"))
    }

    @Test func olderIntelWithoutSecurityChipCannotBeFullyVerified() throws {
        let result = try finding(cleanIntel(securityChip: nil))
        #expect(result.status == .unverified)
    }

    @Test func amdProcessorMeansNotAMac() throws {
        let runner = cleanIntel(securityChip: nil)
        runner.stub(Tool.sysctl, "-n", "machdep.cpu.vendor", output: "AuthenticAMD\n")
        let result = try finding(runner)
        #expect(result.status == .problem)
        #expect(result.details.contains { $0.contains("AMD") })
    }

    @Test func hackintoshKernelExtensionsAreAProblem() throws {
        let runner = cleanIntel(securityChip: nil)
        runner.stub(Tool.kmutil, "showloaded", "--list-only", output: Fixtures.hackintoshKexts)
        let result = try finding(runner)
        #expect(result.status == .problem)
        #expect(result.details.contains { $0.contains("as.vit9696.Lilu") })
        #expect(result.details.contains { $0.contains("as.vit9696.VirtualSMC") })
    }

    @Test func openCoreBootloaderIsAProblem() throws {
        let runner = cleanIntel()
        runner.stub(Tool.nvram, Fixtures.openCoreVariable, output: "\(Fixtures.openCoreVariable)\tREL-100-2024-05-06\n")
        let result = try finding(runner)
        #expect(result.status == .problem)
        #expect(result.details.contains { $0.contains("OpenCore") })
    }

    @Test func virtualMachineIsAProblem() throws {
        let runner = cleanAppleSilicon()
        runner.stubHardware(Fixtures.hardware(Fixtures.appleSiliconHardware,
                                              set: ["machine_model": "VirtualMac2,1", "machine_name": "Apple Virtual Machine 1"]))
        let result = try finding(runner)
        #expect(result.status == .problem)
        #expect(result.summary.lowercased().contains("virtual machine"))
    }

    @Test func customStartupArgumentsNeedAttention() throws {
        let runner = cleanAppleSilicon()
        runner.stub(Tool.nvram, "boot-args", output: "boot-args\t-v\n")
        let result = try finding(runner)
        #expect(result.status == .attention)
        #expect(result.details.contains { $0.contains("-v") })
    }

    @Test func hackintoshStartupArgumentsAreAProblem() throws {
        let runner = cleanIntel()
        runner.stub(Tool.nvram, "boot-args", output: "boot-args\t-v alcid=1 -lilubetaall\n")
        let result = try finding(runner)
        #expect(result.status == .problem)
    }

    @Test func intelMacWhoseDriversCannotBeListedIsNotCalledGood() throws {
        let runner = cleanIntel()
        runner.stubFailure(Tool.kmutil, "showloaded", "--list-only", error: "kmutil: permission denied")
        let result = try finding(runner)
        #expect(result.status == .unverified)
        #expect(result.details.contains { $0.contains("drivers") })
    }

    @Test func appleChipStillGoodWhenDriversCannotBeListed() throws {
        let runner = cleanAppleSilicon()
        runner.stubFailure(Tool.kmutil, "showloaded", "--list-only", error: "kmutil: permission denied")
        #expect(try finding(runner).status == .good)
    }

    @Test func unreadableHardwareInfoCannotBeVerified() throws {
        let runner = cleanIntel(securityChip: nil)
        runner.stubFailure(Tool.systemProfiler, "-json", "SPHardwareDataType", error: "boom")
        runner.stubFailure(Tool.sysctl, "-n", "machdep.cpu.vendor", error: "boom")
        let result = try finding(runner)
        #expect(result.status == .unverified)
    }
}

@Suite("Model and serial number")
struct IdentityCheckTests {
    private func finding(_ hardware: [String: Any], redact: Bool = false) throws -> Finding {
        let runner = FakeRunner()
        runner.stubHardware(hardware)
        return try #require(IdentityCheck().run(in: makeContext(runner, redact: redact)))
    }

    @Test func validSerialAsksBuyerToCompareByHand() throws {
        let result = try finding(Fixtures.intelHardware)
        #expect(result.status == .unverified)
        #expect(result.summary.contains("C02ZK1ABMD6T"))
        #expect(result.summary.contains("MacBook Pro"))
        #expect(result.advice?.contains("checkcoverage.apple.com") == true)
    }

    @Test func redactedReportHidesMostOfTheSerial() throws {
        let result = try finding(Fixtures.intelHardware, redact: true)
        #expect(!result.summary.contains("C02ZK1ABMD6T"))
        #expect(result.summary.contains("D6T"))
    }

    @Test func missingSerialIsAProblem() throws {
        let result = try finding(Fixtures.hardware(Fixtures.intelHardware, set: ["serial_number": "Not Available"]))
        #expect(result.status == .problem)
    }

    @Test func placeholderSerialIsAProblem() throws {
        let result = try finding(Fixtures.hardware(Fixtures.intelHardware, set: ["serial_number": "To be filled by O.E.M."]))
        #expect(result.status == .problem)
    }

    @Test func absentSerialIsAProblem() throws {
        let result = try finding(Fixtures.hardware(Fixtures.intelHardware, remove: ["serial_number"]))
        #expect(result.status == .problem)
    }

    @Test func desktopModelNeedsAttentionWhenBuyingALaptop() throws {
        let result = try finding(Fixtures.hardware(Fixtures.intelHardware,
                                                   set: ["machine_name": "iMac", "machine_model": "iMac19,1"]))
        #expect(result.status == .attention)
        #expect(result.summary.contains("iMac"))
    }

    @Test func unreadableHardwareInfoCannotBeVerified() throws {
        let runner = FakeRunner()
        runner.stubFailure(Tool.systemProfiler, "-json", "SPHardwareDataType", error: "boom")
        let result = try #require(IdentityCheck().run(in: makeContext(runner)))
        #expect(result.status == .unverified)
    }
}

@Suite("Battery")
struct BatteryCheckTests {
    private func finding(_ power: String, hardware: [String: Any] = Fixtures.intelHardware) -> Finding? {
        let runner = FakeRunner()
        runner.stubHardware(hardware)
        runner.stub(Tool.systemProfiler, "-json", "SPPowerDataType", output: power)
        return BatteryCheck().run(in: makeContext(runner))
    }

    @Test func healthyBatteryIsGood() throws {
        let result = try #require(finding(Fixtures.battery(cycles: 120, health: "Good", maxCapacity: "95%")))
        #expect(result.status == .good)
        #expect(result.summary.contains("120"))
    }

    @Test func manyCyclesNeedAttention() throws {
        let result = try #require(finding(Fixtures.battery(cycles: 941, health: "Good")))
        #expect(result.status == .attention)
    }

    @Test func overRatedCyclesIsAProblem() throws {
        let result = try #require(finding(Fixtures.battery(cycles: 1240, health: "Good")))
        #expect(result.status == .problem)
    }

    @Test func serviceRecommendedIsAProblem() throws {
        let result = try #require(finding(Fixtures.battery(cycles: 300, health: "Service Recommended")))
        #expect(result.status == .problem)
    }

    @Test func lowCapacityIsAProblem() throws {
        let result = try #require(finding(Fixtures.battery(cycles: 300, health: "Normal", maxCapacity: "78%")))
        #expect(result.status == .problem)
    }

    @Test func wornCapacityNeedsAttention() throws {
        let result = try #require(finding(Fixtures.battery(cycles: 300, health: "Normal", maxCapacity: "83%")))
        #expect(result.status == .attention)
    }

    @Test func laptopWithoutBatteryIsAProblem() throws {
        let result = try #require(finding(Fixtures.noBattery))
        #expect(result.status == .problem)
    }

    @Test func desktopWithoutBatteryIsSkipped() {
        let desktop = Fixtures.hardware(Fixtures.intelHardware, set: ["machine_name": "Mac mini"])
        #expect(finding(Fixtures.noBattery, hardware: desktop) == nil)
    }

    @Test func unknownHealthWordingCannotBeVerified() throws {
        let result = try #require(finding(Fixtures.battery(cycles: nil, health: "Wobbly")))
        #expect(result.status == .unverified)
    }
}
