import Foundation

/// Is this a real Mac, rather than a PC running hacked macOS ("Hackintosh") or a virtual machine?
public struct GenuineHardwareCheck: Check {
    public let id = "hardware.genuine"
    public let title = "Real Apple hardware"

    static let openCoreVariable = "4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102:opencore-version"

    public init() {}

    public func run(in context: CheckContext) -> Finding? {
        var redFlags: [String] = []
        var cautions: [String] = []

        let model = context.hardwareValue("machine_model") ?? ""
        let isVirtualMachine = ["virtual", "vmware", "parallels"].contains { model.lowercased().contains($0) }
        if isVirtualMachine {
            redFlags.append("Model identifier is \"\(model)\", which belongs to a virtual machine.")
        }

        let vendor = context.run(Tool.sysctl, ["-n", "machdep.cpu.vendor"])
        if vendor.succeeded, vendor.output.contains("AMD") {
            redFlags.append("The processor is made by AMD (\(vendor.output)). No Mac has ever had an AMD processor.")
        }

        let kexts = context.run(Tool.kmutil, ["showloaded", "--list-only"])
        if kexts.succeeded {
            let found = HackintoshSignatures.kernelExtensions(in: kexts.stdout)
            if !found.isEmpty {
                redFlags.append("Hackintosh drivers are loaded: \(found.joined(separator: ", ")).")
            }
        }
        let driversUnchecked = !kexts.succeeded

        if context.run(Tool.nvram, [Self.openCoreVariable]).succeeded {
            redFlags.append("The OpenCore bootloader is installed. It's used to run macOS on non-Apple computers.")
        }

        if let bootArgs = startupArguments(context) {
            if HackintoshSignatures.isHackintoshStartupArgument(bootArgs) {
                redFlags.append("Startup arguments typical of a Hackintosh are set: \(bootArgs)")
            } else {
                cautions.append("Custom startup arguments are set: \(bootArgs). Macs normally have none.")
            }
        }

        if !redFlags.isEmpty {
            return Finding(
                id: id, title: title, status: .problem,
                summary: isVirtualMachine
                    ? "This is a virtual machine, not macOS running directly on a Mac."
                    : "Signs that this is not a genuine Mac, or that its macOS has been modified.",
                details: redFlags + cautions,
                advice: "Don't buy. Genuine Macs never show these signs.")
        }

        let positive: (status: Status, summary: String, advice: String?)
        if context.isAppleSilicon {
            let chip = context.hardwareValue("chip_type") ?? "Apple silicon"
            positive = (.good, "Genuine Apple chip (\(chip)). A PC can't imitate a Mac with an Apple chip.", nil)
        } else if context.hardware == nil && !vendor.succeeded {
            positive = (.unverified, "Couldn't read the hardware information.", "Run the scan again.")
        } else if securityChipName(context)?.contains("T2") == true {
            if driversUnchecked {
                cautions.append("Couldn't list the loaded drivers, so Hackintosh drivers can't be ruled out.")
                positive = (.unverified, "Intel Mac with Apple's T2 security chip, but the check couldn't finish.",
                            "Run the scan again.")
            } else {
                positive = (.good, "Intel Mac with Apple's T2 security chip, and no signs of a Hackintosh.", nil)
            }
        } else {
            positive = (.unverified,
                        "Older Intel Mac without Apple's T2 security chip. No signs of a fake, but it can't be fully proven.",
                        "Check the serial number on Apple's coverage page and make sure the model there matches.")
        }

        if !cautions.isEmpty && positive.status == .good {
            return Finding(id: id, title: title, status: .attention, summary: positive.summary, details: cautions,
                           advice: "Ask the seller why startup settings were changed.")
        }
        return Finding(id: id, title: title, status: positive.status, summary: positive.summary,
                       details: cautions, advice: positive.advice)
    }

    private func startupArguments(_ context: CheckContext) -> String? {
        let result = context.run(Tool.nvram, ["boot-args"])
        guard result.succeeded else { return nil }
        var value = result.output
        if let tab = value.firstIndex(of: "\t") {
            value = String(value[value.index(after: tab)...])
        } else if value.hasPrefix("boot-args") {
            value = String(value.dropFirst("boot-args".count))
        }
        value = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    private func securityChipName(_ context: CheckContext) -> String? {
        context.profilerItems("SPiBridgeDataType")?
            .compactMap { $0["ibridge_model_name"] as? String }
            .first
    }
}

enum HackintoshSignatures {
    private static let bundlePrefixes = [
        "as.vit9696.", "as.acidanthera.", "as.lvs1974.", "org.acidanthera.", "org.netkas.",
        "org.rehabman.", "com.alexandred.", "me.kishorprins.", "com.zxystd.", "ru.usrsse2.", "org.voodoo.",
    ]

    private static let driverNames: Set<String> = [
        "fakesmc", "virtualsmc", "lilu", "whatevergreen", "applealc", "voodoops2controller", "voodooi2c",
        "voodoohda", "fakepciid", "nullcpupowermanagement", "itlwm", "airportitlwm", "smcprocessor",
        "smcsuperio", "cputscsync", "usbinjectall", "intelmausi", "realtekrtl8111",
    ]

    private static let startupMarkers = [
        "-lilu", "alcid=", "-wegnoegpu", "-wegbeta", "agdpmod", "-igfxvesa", "-radvesa", "-no_compat_check",
        "amfi_get_out_of_my_way", "-amfipassbeta", "revpatch", "-revasset", "npci=", "-disablegfxfirmware",
        "-alcbeta", "-vsmcbeta", "shikigva", "-cdfon", "igfxonln", "-nehalem_error_disable",
    ]

    /// Bundle IDs of loaded drivers that only Hackintoshes use.
    static func kernelExtensions(in kmutilOutput: String) -> [String] {
        var found: [String] = []
        for line in kmutilOutput.split(whereSeparator: \.isNewline) {
            let tokens = line.split(whereSeparator: \.isWhitespace).map(String.init)
            guard let index = tokens.indices.dropLast().first(where: { tokens[$0 + 1].hasPrefix("(") }) else { continue }
            let bundleID = tokens[index]
            let lowered = bundleID.lowercased()
            guard !lowered.hasPrefix("com.apple.") else { continue }
            let lastComponent = lowered.split(separator: ".").last.map(String.init) ?? lowered
            if bundlePrefixes.contains(where: { lowered.hasPrefix($0) }) || driverNames.contains(lastComponent) {
                found.append(bundleID)
            }
        }
        return found
    }

    static func isHackintoshStartupArgument(_ arguments: String) -> Bool {
        arguments.lowercased()
            .split(whereSeparator: \.isWhitespace)
            .contains { token in startupMarkers.contains { token.hasPrefix($0) } }
    }
}

/// Model and serial number: shown so the buyer can compare them with the case, the box and Apple.
public struct IdentityCheck: Check {
    public let id = "hardware.identity"
    public let title = "Model and serial number"

    public init() {}

    public func run(in context: CheckContext) -> Finding? {
        guard context.hardware != nil else {
            return Finding(id: id, title: title, status: .unverified,
                           summary: "Couldn't read the model and serial number.", advice: "Run the scan again.")
        }
        let name = context.hardwareValue("machine_name") ?? "Unknown model"
        let model = context.hardwareValue("machine_model").map { " (\($0))" } ?? ""
        let modelText = name + model
        let redact = context.options.redact

        guard let serial = context.hardwareValue("serial_number"), Self.isPlausibleSerial(serial) else {
            let shown = context.hardwareValue("serial_number").map { "\"\($0)\"" } ?? "none"
            return Finding(
                id: id, title: title, status: .problem,
                summary: "\(modelText) doesn't report a valid serial number (\(shown)).",
                details: ["Every genuine Mac has a unique serial number. A missing or placeholder serial points to a "
                          + "logic board replaced outside Apple, or to a fake."],
                advice: "Don't buy unless the seller can explain it with an Apple repair receipt.")
        }

        let compareAdvice = "Compare this serial with the one printed on the bottom of the case (and on the box, if "
            + "there is one). Then enter it at checkcoverage.apple.com: the model shown there must match."
        let serialText = Mask.serial(serial, redact: redact)

        guard name.contains("MacBook") else {
            return Finding(
                id: id, title: title, status: .attention,
                summary: "This computer says it is a \(modelText), serial \(serialText).",
                details: ["If you're holding a laptop, that doesn't match: a genuine MacBook reports itself as a MacBook."],
                advice: compareAdvice)
        }

        return Finding(
            id: id, title: title, status: .unverified,
            summary: "\(modelText), serial \(serialText).",
            details: ["Only Apple can confirm a serial number, so check it yourself."],
            advice: compareAdvice)
    }

    /// Mac serials are 10 (2021 and later) to 12 characters, uppercase letters and digits.
    static func isPlausibleSerial(_ serial: String) -> Bool {
        (10...12).contains(serial.count)
            && serial.allSatisfy { $0.isASCII && ($0.isUppercase || $0.isNumber) }
    }
}

public struct BatteryCheck: Check {
    public let id = "hardware.battery"
    public let title = "Battery"

    public init() {}

    public func run(in context: CheckContext) -> Finding? {
        guard let items = context.profilerItems("SPPowerDataType") else {
            return Finding(id: id, title: title, status: .unverified, summary: "Couldn't read the battery information.")
        }
        guard let battery = items.first(where: { ($0["_name"] as? String) == "spbattery_information" }) else {
            guard context.isLaptop else { return nil }
            return Finding(id: id, title: title, status: .problem, summary: "No battery detected in this MacBook.",
                           advice: "The battery may be missing, dead or disconnected. Factor a repair into the price.")
        }

        let info = battery["sppower_battery_health_info"] as? [String: Any] ?? [:]
        let cycles = info["sppower_battery_cycle_count"] as? Int
        let health = info["sppower_battery_health"] as? String
        let capacity = (info["sppower_battery_health_maximum_capacity"] as? String)
            .flatMap { Int($0.filter(\.isNumber)) }

        var statuses: [Status] = []
        var details: [String] = []

        if let health {
            let lowered = health.lowercased()
            if ["service", "replace", "poor", "check"].contains(where: lowered.contains) {
                statuses.append(.problem)
                details.append("macOS reports the battery condition as \"\(health)\".")
            } else if lowered.contains("fair") {
                statuses.append(.attention)
            } else if lowered.contains("good") || lowered.contains("normal") {
                statuses.append(.good)
            } else {
                statuses.append(.unverified)
                details.append("Unfamiliar battery condition: \"\(health)\".")
            }
        }
        if let cycles {
            if cycles > 1000 {
                statuses.append(.problem)
                details.append("\(cycles) charge cycles is past the 1000 cycles Apple rates MacBook batteries for.")
            } else if cycles > 800 {
                statuses.append(.attention)
                details.append("\(cycles) of the 1000 charge cycles Apple rates MacBook batteries for are used.")
            } else {
                statuses.append(.good)
            }
        }
        if let capacity {
            if capacity < 80 {
                statuses.append(.problem)
                details.append("The battery holds \(capacity)% of its original charge; Apple recommends service below 80%.")
            } else if capacity < 85 {
                statuses.append(.attention)
                details.append("The battery holds \(capacity)% of its original charge.")
            } else {
                statuses.append(.good)
            }
        }

        guard !statuses.isEmpty else {
            return Finding(id: id, title: title, status: .unverified, summary: "Couldn't read the battery health.")
        }

        var parts = [health.map { "condition \"\($0)\"" } ?? "condition unknown"]
        parts.append(cycles.map { "\($0) charge cycles" } ?? "cycle count unknown")
        if let capacity { parts.append("\(capacity)% of original capacity") }
        let status = Status.worst(statuses)
        let advice: String? = switch status {
        case .problem: "The battery needs replacing soon. Factor that into the price."
        case .attention: "The battery is worn: expect shorter battery life and a replacement in the coming years."
        default: nil
        }
        return Finding(id: id, title: title, status: status, summary: "Battery: " + parts.joined(separator: ", ") + ".",
                       details: details, advice: advice)
    }
}
