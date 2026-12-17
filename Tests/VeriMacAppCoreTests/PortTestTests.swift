import Testing
@testable import VeriMacAppCore

private let appleVendor = 0x05AC

private func device(
    _ id: UInt64, _ name: String, vendor: Int? = 0x18D1, location: UInt32 = 0x0110_0000, speed: Int? = 2
) -> USBDevice {
    USBDevice(registryID: id, name: name, vendorID: vendor, locationID: location, speedCode: speed)
}

/// Devices every Intel MacBook with a T2 chip shows before anything is plugged in.
private let builtIn = [
    device(1, "Apple T2 Controller", vendor: appleVendor, location: 0x8010_0000),
    device(2, "FaceTime HD Camera (Built-in)", vendor: appleVendor, location: 0x8020_0000),
]

@Suite("USB devices")
struct USBDeviceTests {
    @Test func negativeRegistryValuesBecomeLocationIDs() {
        // ioreg shows 0x80100000 as 18446744071563116544 (a sign-extended 32-bit number).
        #expect(USBDevice.locationID(fromRegistryValue: Int64(bitPattern: 18_446_744_071_563_116_544)) == 0x8010_0000)
        #expect(USBDevice.locationID(fromRegistryValue: 0x0110_0000) == 0x0110_0000)
    }

    @Test func devicesBehindAHubBelongToTheSameMacPort() {
        #expect(device(1, "Phone", location: 0x0110_0000).macPort == device(2, "Phone", location: 0x0114_0000).macPort)
        #expect(device(1, "Phone", location: 0x0110_0000).macPort != device(2, "Phone", location: 0x0120_0000).macPort)
    }

    @Test func speedsAreDescribedInPlainWords() {
        #expect(device(1, "x", speed: 2).speedDescription == "USB 2 (480 Mb/s)")
        #expect(device(1, "x", speed: 3).speedDescription == "USB 3 (5 Gb/s)")
        #expect(device(1, "x", speed: nil).speedDescription == nil)
    }

    @Test func newerSpeedNumbersAreTranslated() {
        #expect(USBDevice.speedCode(fromUSBSpeed: 3) == 2) // high speed
        #expect(USBDevice.speedCode(fromUSBSpeed: 4) == 3) // super speed
        #expect(USBDevice.speedCode(fromUSBSpeed: 99) == nil)
    }

    @Test func appleBuiltInPartsAreNotMistakenForAPhone() {
        #expect(builtIn.allSatisfy { $0.isAppleInternal })
        #expect(!device(3, "iPhone", vendor: appleVendor).isAppleInternal)
        #expect(!device(3, "Pixel 8", vendor: 0x18D1).isAppleInternal)
    }
}

@Suite("Port test")
struct PortTestTests {
    @Test func devicesAlreadyPresentAreIgnored() {
        var test = PortTest(existingDevices: builtIn)
        #expect(test.update(with: builtIn).isEmpty)
        #expect(test.ports.isEmpty)
    }

    @Test func aPhoneAlreadyPluggedInIsNamedSoItCanBeReplugged() {
        let phone = device(9, "Pixel 8")
        let test = PortTest(existingDevices: builtIn + [phone])
        #expect(test.alreadyConnected.map(\.name) == ["Pixel 8"])
        #expect(PortTest(existingDevices: builtIn).alreadyConnected.isEmpty)
    }

    @Test func aRepluggedPhoneCountsAndIsNoLongerWaitingToBeReplugged() {
        let phone = device(9, "Pixel 8")
        var test = PortTest(existingDevices: builtIn + [phone])
        #expect(test.update(with: builtIn + [phone]).isEmpty)
        #expect(test.alreadyConnected.map(\.name) == ["Pixel 8"])

        #expect(test.update(with: builtIn).isEmpty)  // unplugged: it was never counted, so no "unplugged" event
        #expect(test.alreadyConnected.isEmpty)

        let events = test.update(with: builtIn + [device(11, "Pixel 8")])  // macOS gives it a new id
        #expect(events.count == 1)
        #expect(test.ports.map(\.deviceName) == ["Pixel 8"])
    }

    @Test func pluggingInAPhoneProvesThePortWorks() {
        var test = PortTest(existingDevices: builtIn)
        let events = test.update(with: builtIn + [device(10, "iPhone", vendor: appleVendor)])
        let port = TestedPort(number: 1, macPort: 0x011, deviceName: "iPhone", speed: "USB 2 (480 Mb/s)")
        #expect(events == [.portWorks(port)])
        #expect(test.ports == [port])
        #expect(test.connectedDevice?.name == "iPhone")
    }

    @Test func stayingPluggedInDoesNotRepeatTheEvent() {
        var test = PortTest(existingDevices: builtIn)
        _ = test.update(with: builtIn + [device(10, "Pixel 8")])
        #expect(test.update(with: builtIn + [device(10, "Pixel 8")]).isEmpty)
    }

    @Test func unpluggingIsReported() {
        var test = PortTest(existingDevices: builtIn)
        _ = test.update(with: builtIn + [device(10, "Pixel 8")])
        #expect(test.update(with: builtIn) == [.unplugged])
        #expect(test.connectedDevice == nil)
    }

    @Test func eachPortIsCountedOnce() {
        var test = PortTest(existingDevices: builtIn)
        _ = test.update(with: builtIn + [device(10, "Pixel 8", location: 0x0110_0000)])
        _ = test.update(with: builtIn)
        // Plugged back into the same port: the phone gets a new registry id.
        let again = test.update(with: builtIn + [device(11, "Pixel 8", location: 0x0110_0000)])
        #expect(again == [.portAlreadyTested(test.ports[0])])
        _ = test.update(with: builtIn)
        let second = test.update(with: builtIn + [device(12, "Pixel 8", location: 0x0210_0000)])
        #expect(test.ports.map(\.number) == [1, 2])
        #expect(second == [.portWorks(test.ports[1])])
    }

    @Test func aPhoneThatShowsUpAsTwoDevicesCountsOnce() {
        var test = PortTest(existingDevices: builtIn)
        let events = test.update(with: builtIn + [
            device(10, "USB Hub", location: 0x0110_0000),
            device(11, "Pixel 8", location: 0x0111_0000),
        ])
        #expect(events.count == 1)
        #expect(test.ports.count == 1)
    }

    @Test func appleBuiltInPartsReappearingAreIgnored() {
        var test = PortTest(existingDevices: builtIn)
        #expect(test.update(with: builtIn + [device(20, "Apple Internal Keyboard / Trackpad", vendor: appleVendor)]).isEmpty)
    }
}

private let dock = PortConnection.thunderboltDevice(registryID: 50, name: "CalDigit TS3", socket: 2)
private let usbCPower = ExternalPower(watts: 15, familyCode: -536_854_518)

private func snapshot(
    usb: [USBDevice] = builtIn, thunderbolt: [PortConnection] = [], power: ExternalPower? = nil
) -> PortSnapshot {
    PortSnapshot(usb: usb, thunderbolt: thunderbolt, power: power)
}

@Suite("Port test: Thunderbolt")
struct ThunderboltPortTests {
    @Test func aThunderboltDeviceProvesThePortWorks() {
        var test = PortTest(start: snapshot())
        let events = test.update(with: snapshot(thunderbolt: [dock]))
        let port = TestedPort(number: 1, macPort: 0x1_0002, deviceName: "CalDigit TS3", speed: "Thunderbolt")
        #expect(events == [.portWorks(port)])
    }

    @Test func anotherMacOverThunderboltCounts() {
        var test = PortTest(start: snapshot())
        let otherMac = PortConnection.thunderboltBridge(registryID: 60, interfaceUnit: 1)
        #expect(test.update(with: snapshot(thunderbolt: [otherMac])).count == 1)
        #expect(test.ports.map(\.deviceName) == ["Another Mac"])
        #expect(test.ports.map(\.speed) == ["Thunderbolt"])
    }

    @Test func theSameSocketIsTheSamePort() {
        var test = PortTest(start: snapshot())
        _ = test.update(with: snapshot(thunderbolt: [dock]))
        _ = test.update(with: snapshot())
        let display = PortConnection.thunderboltDevice(registryID: 51, name: "Studio Display", socket: 2)
        #expect(test.update(with: snapshot(thunderbolt: [display])) == [.portAlreadyTested(test.ports[0])])
    }

    @Test func unnamedDevicesGetAPlainName() {
        #expect(PortConnection.thunderboltDevice(registryID: 1, name: nil, socket: 1).name == "Thunderbolt device")
        #expect(PortConnection.thunderboltDevice(registryID: 1, name: "  ", socket: 1).name == "Thunderbolt device")
    }

    @Test func aNetworkLinkMustBeValidAndActive() {
        #expect(!PortConnection.isActiveLink(status: 0))
        #expect(!PortConnection.isActiveLink(status: 1))  // what every idle Thunderbolt port reports
        #expect(PortConnection.isActiveLink(status: 3))
    }

    @Test func thunderboltDevicesAlreadyPluggedInAreNamed() {
        let test = PortTest(start: snapshot(thunderbolt: [dock]))
        #expect(test.alreadyConnected.map(\.name) == ["CalDigit TS3"])
    }
}

@Suite("Port test: power without data")
struct PowerOnlyTests {
    @Test func readsMacOSPowerAdapterDetails() {
        // What this Mac reported with another Mac on a charge cable.
        let details: [String: Any] = ["Watts": 15, "FamilyCode": -536_854_518, "Current": 3000, "AdapterVoltage": 5000]
        #expect(ExternalPower(adapterDetails: details) == usbCPower)
        #expect(ExternalPower(adapterDetails: [:]) == nil)
        #expect(ExternalPower(adapterDetails: ["Watts": 0]) == nil)
    }

    @Test func powerWithNoDataIsReportedOnceAfterAShortWait() {
        var test = PortTest(start: snapshot())
        for _ in 1..<PortTest.powerWaitPolls {
            #expect(test.update(with: snapshot(power: usbCPower)).isEmpty)
        }
        #expect(test.update(with: snapshot(power: usbCPower)) == [.powerWithoutData(usbCPower)])
        #expect(test.update(with: snapshot(power: usbCPower)).isEmpty)
        #expect(test.ports.isEmpty)
    }

    @Test func powerThatComesWithDataIsJustAWorkingPort() {
        var test = PortTest(start: snapshot())
        _ = test.update(with: snapshot(power: usbCPower))
        #expect(test.update(with: snapshot(thunderbolt: [dock], power: usbCPower)).count == 1)
        for _ in 0..<PortTest.powerWaitPolls {
            #expect(test.update(with: snapshot(thunderbolt: [dock], power: usbCPower)).isEmpty)
        }
    }

    @Test func aChargerAlreadyConnectedIsIgnored() {
        var test = PortTest(start: snapshot(power: usbCPower))
        for _ in 0...PortTest.powerWaitPolls {
            #expect(test.update(with: snapshot(power: usbCPower)).isEmpty)
        }
    }

    @Test func unpluggingBeforeTheWaitEndsReportsNothing() {
        var test = PortTest(start: snapshot())
        _ = test.update(with: snapshot(power: usbCPower))
        for _ in 0...PortTest.powerWaitPolls {
            #expect(test.update(with: snapshot()).isEmpty)
        }
    }
}
