import AppKit
import CoreImage.CIFilterBuiltins
import IOKit
import IOKit.ps
import VeriMacAppCore

/// Reads the USB devices macOS currently sees.
enum USBRegistry {
    static func devices() -> [USBDevice] {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOUSBHostDevice"), &iterator)
                == KERN_SUCCESS else { return [] }
        defer { IOObjectRelease(iterator) }

        var devices: [USBDevice] = []
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            func property(_ key: String) -> Any? {
                IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
            }
            guard let location = property("locationID") as? NSNumber else { continue }
            var registryID: UInt64 = 0
            IORegistryEntryGetRegistryEntryID(service, &registryID)
            let name = (property("USB Product Name") as? String) ?? (property("kUSBProductString") as? String) ?? "USB device"
            let speed = (property("Device Speed") as? NSNumber)?.intValue
                ?? (property("USBSpeed") as? NSNumber).flatMap { USBDevice.speedCode(fromUSBSpeed: $0.intValue) }
            devices.append(USBDevice(
                registryID: registryID,
                name: name,
                vendorID: (property("idVendor") as? NSNumber)?.intValue,
                locationID: USBDevice.locationID(fromRegistryValue: location.int64Value),
                speedCode: speed))
        }
        return devices
    }
}

/// Reads Thunderbolt docks, displays and drives, and other Macs linked over Thunderbolt.
enum ThunderboltRegistry {
    static func connections() -> [PortConnection] {
        var found: [PortConnection] = []
        forEachService(matching: "IOThunderboltSwitch") { service in
            // Depth 0 is the Mac's own Thunderbolt chip; depth 1 is something plugged straight into it.
            guard (property(service, "Depth") as? NSNumber)?.intValue == 1 else { return }
            let socket = (search(service, "Socket ID", options: kIORegistryIterateParents) as? String).flatMap { Int($0) }
            found.append(.thunderboltDevice(registryID: registryID(service),
                                            name: property(service, "Device Model Name") as? String, socket: socket))
        }
        forEachService(matching: "AppleThunderboltIPPort") { service in
            guard let status = property(service, "IOLinkStatus") as? NSNumber,
                  PortConnection.isActiveLink(status: status.intValue) else { return }
            let unit = (search(service, "IOInterfaceUnit", options: 0) as? NSNumber)?.intValue ?? 0
            found.append(.thunderboltBridge(registryID: registryID(service), interfaceUnit: unit))
        }
        return found
    }

    private static func forEachService(matching className: String, _ body: (io_object_t) -> Void) {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching(className), &iterator) == KERN_SUCCESS
        else { return }
        defer { IOObjectRelease(iterator) }
        while case let service = IOIteratorNext(iterator), service != 0 {
            body(service)
            IOObjectRelease(service)
        }
    }

    private static func property(_ service: io_object_t, _ key: String) -> Any? {
        IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue()
    }

    /// Looks for the key on the entry itself, then on its children (or parents, with kIORegistryIterateParents).
    private static func search(_ service: io_object_t, _ key: String, options: Int) -> Any? {
        IORegistryEntrySearchCFProperty(service, kIOServicePlane, key as CFString, kCFAllocatorDefault,
                                        IOOptionBits(kIORegistryIterateRecursively | options))
    }

    private static func registryID(_ service: io_object_t) -> UInt64 {
        var id: UInt64 = 0
        IORegistryEntryGetRegistryEntryID(service, &id)
        return id
    }
}

enum SystemPorts {
    static func snapshot() -> PortSnapshot {
        let details = IOPSCopyExternalPowerAdapterDetails()?.takeRetainedValue() as? [String: Any]
        return PortSnapshot(usb: USBRegistry.devices(), thunderbolt: ThunderboltRegistry.connections(),
                            power: details.flatMap(ExternalPower.init(adapterDetails:)))
    }
}

enum QRCode {
    static func image(for text: String) -> NSImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(text.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage?.transformed(by: CGAffineTransform(scaleX: 12, y: 12)) else { return nil }
        let representation = NSCIImageRep(ciImage: output)
        let image = NSImage(size: representation.size)
        image.addRepresentation(representation)
        return image
    }
}
