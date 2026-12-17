import Foundation
@testable import VeriMacKit

/// Plays back recorded command output instead of running real tools.
final class FakeRunner: CommandRunning {
    private var responses: [String: CommandResult] = [:]
    private(set) var calls: [String] = []

    func stub(_ executable: String, _ arguments: String..., output: String) {
        responses[key(executable, arguments)] = .success(output)
    }

    func stubFailure(_ executable: String, _ arguments: String..., error: String = "", code: Int32 = 1) {
        responses[key(executable, arguments)] = .failure(error, code: code)
    }

    func stubResult(_ executable: String, _ arguments: String..., result: CommandResult) {
        responses[key(executable, arguments)] = result
    }

    func run(_ executable: String, _ arguments: [String]) -> CommandResult {
        let commandKey = key(executable, arguments)
        calls.append(commandKey)
        return responses[commandKey] ?? .failure("not stubbed: \(commandKey)", code: 127)
    }

    private func key(_ executable: String, _ arguments: [String]) -> String {
        ([executable] + arguments).joined(separator: " ")
    }
}

extension FakeRunner {
    func stubHardware(_ fields: [String: Any]) {
        stub(Tool.systemProfiler, "-json", "SPHardwareDataType",
             output: Fixtures.profiler("SPHardwareDataType", [fields]))
    }

    func stubAppleSilicon(_ isAppleSilicon: Bool) {
        if isAppleSilicon {
            stub(Tool.sysctl, "-n", "hw.optional.arm64", output: "1\n")
        } else {
            stubFailure(Tool.sysctl, "-n", "hw.optional.arm64", error: "sysctl: unknown oid 'hw.optional.arm64'")
        }
    }

    func stubAppleID(_ plist: String, home: String = FakeFiles.defaultHome) {
        stub(Tool.defaults, "export", "\(home)/Library/Preferences/MobileMeAccounts", "-", output: plist)
    }

    func stubNoAppleIDDomain(home: String = FakeFiles.defaultHome) {
        stubFailure(Tool.defaults, "export", "\(home)/Library/Preferences/MobileMeAccounts", "-",
                    error: "Domain \(home)/Library/Preferences/MobileMeAccounts does not exist")
    }
}

struct FakeFiles: FileInspecting {
    static let defaultHome = "/Users/buyer"

    var directories: [String: [String]] = [:]
    var isRoot = false
    var userHomeDirectory = FakeFiles.defaultHome

    func contentsOfDirectory(_ path: String) -> [String]? {
        directories[path]
    }
}

func makeContext(_ runner: FakeRunner, files: FakeFiles = FakeFiles(), redact: Bool = false) -> CheckContext {
    CheckContext(runner: runner, files: files, options: ScanOptions(redact: redact))
}

enum Fixtures {
    static func profiler(_ dataType: String, _ items: [[String: Any]]) -> String {
        let data = try! JSONSerialization.data(withJSONObject: [dataType: items], options: [.prettyPrinted])
        return String(decoding: data, as: UTF8.self)
    }

    static var appleSiliconHardware: [String: Any] {
        [
            "_name": "hardware_overview",
            "activation_lock_status": "activation_lock_disabled",
            "chip_type": "Apple M2",
            "machine_model": "Mac14,2",
            "machine_name": "MacBook Air",
            "physical_memory": "16 GB",
            "serial_number": "K7Q2X9LMNP",
        ]
    }

    static var intelHardware: [String: Any] {
        [
            "_name": "hardware_overview",
            "activation_lock_status": "activation_lock_disabled",
            "cpu_type": "6-Core Intel Core i7",
            "machine_model": "MacBookPro16,1",
            "machine_name": "MacBook Pro",
            "physical_memory": "32 GB",
            "serial_number": "C02ZK1ABMD6T",
        ]
    }

    static func hardware(_ base: [String: Any], set: [String: Any] = [:], remove: [String] = []) -> [String: Any] {
        var fields = base
        for (key, value) in set { fields[key] = value }
        for key in remove { fields.removeValue(forKey: key) }
        return fields
    }

    static func plist(_ object: Any) -> String {
        let data = try! PropertyListSerialization.data(fromPropertyList: object, format: .xml, options: 0)
        return String(decoding: data, as: UTF8.self)
    }

    static func appleIDPlist(email: String, findMy: Bool, managed: Bool = false) -> String {
        plist([
            "Accounts": [[
                "AccountID": email,
                "DisplayName": "Test User",
                "isManagedAppleID": managed,
                "Services": [
                    ["Name": "MOBILE_DOCUMENTS", "Enabled": true],
                    ["Name": "FIND_MY_MAC", "Enabled": findMy],
                ],
            ]],
        ])
    }

    static var noAppleIDPlist: String { plist(["Accounts": [Any]()]) }

    static let openCoreVariable = "4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102:opencore-version"

    static let appleOnlyKexts = """
            1  146 0                  0          0          com.apple.kpi.bsd (25.6.0) 39CC2C26-3F72-3565-89C4-94DFE36DFDF2 <>
            2   11 0                  0          0          com.apple.kpi.dsep (25.6.0) 39CC2C26-3F72-3565-89C4-94DFE36DFDF2 <>
           38    3 0xffffff7f8a0a1000 0x5000     0x5000     com.apple.driver.AppleSMC (3.1.9) 1B2C3D4E-0000-1111-2222-333344445555 <8 6 5 3 2 1>
        """

    static let hackintoshKexts = appleOnlyKexts + """

           45    0 0xffffff7f8a1b2000 0x2c000    0x2c000    as.vit9696.Lilu (1.6.7) 5F1E3B2A-1111-2222-3333-444455556666 <8 6 5 3 2 1>
           46    0 0xffffff7f8a1de000 0x1f000    0x1f000    as.vit9696.VirtualSMC (1.3.2) 6A2B3C4D-1111-2222-3333-444455556666 <45 8 6 5 3 2 1>
        """

    static func battery(cycles: Int?, health: String?, maxCapacity: String? = nil) -> String {
        var info: [String: Any] = [:]
        if let cycles { info["sppower_battery_cycle_count"] = cycles }
        if let health { info["sppower_battery_health"] = health }
        if let maxCapacity { info["sppower_battery_health_maximum_capacity"] = maxCapacity }
        return profiler("SPPowerDataType", [
            ["_name": "spbattery_information", "sppower_battery_health_info": info],
            ["_name": "sppower_ac_charger_information"],
        ])
    }

    static var noBattery: String {
        profiler("SPPowerDataType", [["_name": "sppower_ac_charger_information"]])
    }

    static let netstatHeader = """
        Active Internet connections (including servers)
        Proto Recv-Q Send-Q  Local Address          Foreign Address        (state)

        """

    static let quietNetstat = netstatHeader + """
        tcp4       0      0  *.5000                 *.*                    LISTEN
        tcp6       0      0  *.5000                 *.*                    LISTEN
        tcp4       0      0  127.0.0.1.631          *.*                    LISTEN
        tcp6       0      0  ::1.22                 *.*                    LISTEN
        tcp4       0      0  192.168.1.20.52344     17.57.146.20.443       ESTABLISHED
        """

    static let appleProcesses = """
        /sbin/launchd
        /usr/libexec/logd
        /System/Library/PrivateFrameworks/CoreParsec.framework/parsecd
        /System/Applications/Utilities/Terminal.app/Contents/MacOS/Terminal
        """
}

func makeContext(_ runner: FakeRunner, options: ScanOptions) -> CheckContext {
    CheckContext(runner: runner, files: FakeFiles(), options: options)
}
