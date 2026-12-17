import Foundation

/// A USB device as macOS's device registry describes it.
public struct USBDevice: Equatable, Sendable {
    public let registryID: UInt64
    public let name: String
    public let vendorID: Int?
    /// Position in the USB tree: bus in the top byte, then one 4-bit port number per level.
    public let locationID: UInt32
    /// Classic USB speed numbering: 0 low, 1 full, 2 high, 3 super, 4 super+, 5 super+ 2x2.
    public let speedCode: Int?

    public init(registryID: UInt64, name: String, vendorID: Int?, locationID: UInt32, speedCode: Int?) {
        self.registryID = registryID
        self.name = name
        self.vendorID = vendorID
        self.locationID = locationID
        self.speedCode = speedCode
    }

    /// The registry stores location IDs as sign-extended 64-bit numbers (0x80100000 shows as 18446744071563116544).
    public static func locationID(fromRegistryValue value: Int64) -> UInt32 {
        UInt32(truncatingIfNeeded: value)
    }

    /// Newer macOS versions also report `USBSpeed`, numbered 1 full, 2 low, 3 high, 4 super, 5 super+, 6 super+ 2x2.
    public static func speedCode(fromUSBSpeed value: Int) -> Int? {
        [1: 1, 2: 0, 3: 2, 4: 3, 5: 4, 6: 5][value]
    }

    /// The port on the Mac itself (bus plus first port number), whatever hub or dongle sits behind it.
    public var macPort: UInt32 { locationID >> 20 }

    public var speedDescription: String? {
        switch speedCode {
        case 0: "USB 1 (1.5 Mb/s)"
        case 1: "USB 1 (12 Mb/s)"
        case 2: "USB 2 (480 Mb/s)"
        case 3: "USB 3 (5 Gb/s)"
        case 4: "USB 3 (10 Gb/s)"
        case 5: "USB 3 (20 Gb/s)"
        default: nil
        }
    }

    /// Built-in Apple parts (T2 chip, camera, keyboard…) are USB devices too; ignore them, but not iPhones.
    public var isAppleInternal: Bool {
        vendorID == 0x05AC && !["iPhone", "iPad", "iPod"].contains { name.contains($0) }
    }
}

public struct TestedPort: Equatable, Sendable, Codable {
    public let number: Int
    public let macPort: UInt32
    public let deviceName: String
    public let speed: String?

    public init(number: Int, macPort: UInt32, deviceName: String, speed: String?) {
        self.number = number
        self.macPort = macPort
        self.deviceName = deviceName
        self.speed = speed
    }

    public var line: String {
        "Port \(number): \(deviceName)" + (speed.map { ", \($0)" } ?? "")
    }
}

/// Anything that proves a port carries data: a USB device, a Thunderbolt device, or another Mac.
public struct PortConnection: Equatable, Sendable {
    public let registryID: UInt64
    public let name: String
    /// Which port of the Mac it's on. USB keys come from location IDs (below 0x1000); Thunderbolt keys sit above.
    public let portKey: UInt32
    public let speed: String?
    /// Higher means deeper in the USB tree, so a phone behind a hub is named instead of the hub.
    let depth: UInt32

    public init(registryID: UInt64, name: String, portKey: UInt32, speed: String?, depth: UInt32 = 0) {
        self.registryID = registryID
        self.name = name
        self.portKey = portKey
        self.speed = speed
        self.depth = depth
    }

    /// A dock, display or drive plugged straight into one of the Mac's Thunderbolt ports.
    /// `socket` is the physical port number macOS gives that port ("Socket ID").
    public static func thunderboltDevice(registryID: UInt64, name: String?, socket: Int?) -> PortConnection {
        let trimmed = name?.trimmingCharacters(in: .whitespaces) ?? ""
        return PortConnection(registryID: registryID, name: trimmed.isEmpty ? "Thunderbolt device" : trimmed,
                              portKey: 0x1_0000 + UInt32(clamping: socket ?? 0xFF), speed: "Thunderbolt")
    }

    /// Another Mac, which shows up as an active Thunderbolt Bridge network link rather than as a device.
    public static func thunderboltBridge(registryID: UInt64, interfaceUnit: Int) -> PortConnection {
        PortConnection(registryID: registryID, name: "Another Mac", portKey: 0x2_0000 + UInt32(clamping: interfaceUnit),
                       speed: "Thunderbolt")
    }

    /// A network port's `IOLinkStatus`: bit 0 means the status is valid, bit 1 that the link is up.
    public static func isActiveLink(status: Int) -> Bool {
        status & 0b11 == 0b11
    }
}

extension USBDevice {
    var connection: PortConnection {
        PortConnection(registryID: registryID, name: name, portKey: macPort, speed: speedDescription, depth: locationID)
    }
}

/// Power coming into the Mac from a charger, or from whatever is on the other end of a USB-C cable.
public struct ExternalPower: Equatable, Sendable {
    public let watts: Int
    public let familyCode: Int?

    public init(watts: Int, familyCode: Int?) {
        self.watts = watts
        self.familyCode = familyCode
    }

    /// Reads the dictionary from `IOPSCopyExternalPowerAdapterDetails()`.
    public init?(adapterDetails: [String: Any]) {
        guard let watts = (adapterDetails["Watts"] as? NSNumber)?.intValue, watts > 0 else { return nil }
        self.init(watts: watts, familyCode: (adapterDetails["FamilyCode"] as? NSNumber)?.intValue)
    }
}

/// Everything the port test looks at, read about once a second.
public struct PortSnapshot: Equatable, Sendable {
    public var usb: [USBDevice]
    public var thunderbolt: [PortConnection]
    public var power: ExternalPower?

    public init(usb: [USBDevice], thunderbolt: [PortConnection] = [], power: ExternalPower? = nil) {
        self.usb = usb
        self.thunderbolt = thunderbolt
        self.power = power
    }

    /// Built-in Apple parts are left out.
    var externalConnections: [PortConnection] {
        usb.filter { !$0.isAppleInternal }.map(\.connection) + thunderbolt
    }
}

/// Follows the buyer plugging a phone into each port in turn. Feed it a snapshot every second or so.
public struct PortTest: Sendable {
    public enum Event: Equatable, Sendable {
        case portWorks(TestedPort)
        case portAlreadyTested(TestedPort)
        case unplugged
        /// Power arrived but no USB or Thunderbolt connection came with it: a charger, or a cable that only charges.
        case powerWithoutData(ExternalPower)
    }

    /// How many updates to wait after power arrives for a data connection to show up (Thunderbolt takes a few seconds).
    public static let powerWaitPolls = 5

    public private(set) var ports: [TestedPort] = []
    public private(set) var connectedDevice: PortConnection?
    /// External devices (a phone, a dock, another Mac…) that were already plugged in when the test started.
    /// They're ignored until unplugged and plugged back in, so the app asks the buyer to do that.
    public private(set) var alreadyConnected: [PortConnection]
    private let baseline: Set<UInt64>
    private var connected: Set<UInt64> = []
    private var lastPower: ExternalPower?
    private var powerWait: (power: ExternalPower, polls: Int)?

    /// Whatever is connected when the test starts (built-in parts, a mouse, the charger…) is ignored.
    public init(start: PortSnapshot) {
        baseline = Set(start.usb.map(\.registryID) + start.thunderbolt.map(\.registryID))
        alreadyConnected = start.externalConnections
        lastPower = start.power
    }

    public init(existingDevices: [USBDevice]) {
        self.init(start: PortSnapshot(usb: existingDevices))
    }

    public mutating func update(with devices: [USBDevice]) -> [Event] {
        update(with: PortSnapshot(usb: devices))
    }

    public mutating func update(with snapshot: PortSnapshot) -> [Event] {
        let external = snapshot.externalConnections
        let present = Set(external.map(\.registryID))
        alreadyConnected.removeAll { !present.contains($0.registryID) }
        let candidates = external
            .filter { !baseline.contains($0.registryID) }
            .sorted { $0.depth > $1.depth }
        let busyPorts = Set(candidates.filter { connected.contains($0.registryID) }.map(\.portKey))

        var events: [Event] = []
        var handledPorts = Set<UInt32>()
        for connection in candidates where !connected.contains(connection.registryID) {
            guard !busyPorts.contains(connection.portKey), handledPorts.insert(connection.portKey).inserted else { continue }
            if let known = ports.first(where: { $0.macPort == connection.portKey }) {
                events.append(.portAlreadyTested(known))
            } else {
                let port = TestedPort(number: ports.count + 1, macPort: connection.portKey, deviceName: connection.name,
                                      speed: connection.speed)
                ports.append(port)
                events.append(.portWorks(port))
            }
        }
        if !connected.isEmpty && candidates.isEmpty {
            events.append(.unplugged)
        }
        events += checkPower(snapshot.power, dataArrived: !handledPorts.isEmpty)

        connected = Set(candidates.map(\.registryID))
        connectedDevice = candidates.first
        return events
    }

    private mutating func checkPower(_ power: ExternalPower?, dataArrived: Bool) -> [Event] {
        defer { lastPower = power }
        guard let power else {
            powerWait = nil
            return []
        }
        if power != lastPower {
            powerWait = (power, 0)
        }
        guard let wait = powerWait else { return [] }
        if dataArrived {
            powerWait = nil
            return []
        }
        let polls = wait.polls + 1
        guard polls >= Self.powerWaitPolls else {
            powerWait = (wait.power, polls)
            return []
        }
        powerWait = nil
        return [.powerWithoutData(wait.power)]
    }
}
