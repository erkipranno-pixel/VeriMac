import Foundation

/// Something the buyer checks by hand, because software can't.
public struct ManualCheck: Equatable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let detail: String
}

public enum ManualChecklist {
    /// Wording that depends on the report. The web reader fills in the same {serial} and {count}.
    public enum Wording {
        public static let serialKnown = "Compare {serial} with the sticker under the case and on the box."
        public static let serialUnknown =
            "Compare the serial in Apple menu › About This Mac with the sticker under the case and on the box."
        public static let portsNotTested =
            "Not tested. On the Mac, click Test USB ports and plug your phone into each port."
        public static let portsNone = "The port test ran but found none. Try again with a cable that carries data."
        public static let portsOne =
            "The Mac's port test found 1 working port. Make sure that's every port the Mac has."
        public static let portsSome =
            "The Mac's port test found {count} working ports. Make sure that's every port the Mac has."
    }

    /// Every item in order. The "serial" and "ports" details are filled in from the report.
    public static let template: [ManualCheck] = [
        ManualCheck(id: "setup", title: "Erased and set up in front of you",
                    detail: "Setup didn't ask for the previous owner's Apple ID and showed no Remote "
                        + "Management screen."),
        ManualCheck(id: "serial", title: "Serial number matches", detail: ""),
        ManualCheck(id: "coverage", title: "Apple shows the same model",
                    detail: "Enter the serial at checkcoverage.apple.com: the model must match this Mac."),
        ManualCheck(id: "ports", title: "Every USB-C port works", detail: ""),
        ManualCheck(id: "keyboard", title: "Every key works",
                    detail: "Type every key in Notes, including the top row and Touch ID if it has one."),
        ManualCheck(id: "trackpad", title: "Trackpad works", detail: "Click in each corner and try scrolling."),
        ManualCheck(id: "display", title: "Screen is clean",
                    detail: "No dead pixels, marks or uneven light on a white and on a black screen."),
        ManualCheck(id: "sound", title: "Speakers and microphone work",
                    detail: "Play music, then record a voice memo and play it back."),
        ManualCheck(id: "camera", title: "Camera works", detail: "Open Photo Booth."),
        ManualCheck(id: "charging", title: "It charges",
                    detail: "With the charger plugged in, the battery icon shows it charging."),
        ManualCheck(id: "body", title: "No damage", detail: "No dents, bends, missing screws or liquid marks."),
    ]

    public static func items(for summary: ReportSummary) -> [ManualCheck] {
        template.map { item in
            switch item.id {
            case "serial": ManualCheck(id: item.id, title: item.title, detail: serialDetail(summary.serialNumber))
            case "ports": ManualCheck(id: item.id, title: item.title, detail: portsDetail(summary.testedPorts))
            default: item
            }
        }
    }

    static func serialDetail(_ serial: String?) -> String {
        serial.map { Wording.serialKnown.replacingOccurrences(of: "{serial}", with: $0) } ?? Wording.serialUnknown
    }

    static func portsDetail(_ count: Int?) -> String {
        switch count {
        case nil: Wording.portsNotTested
        case 0?: Wording.portsNone
        case 1?: Wording.portsOne
        case let count?: Wording.portsSome.replacingOccurrences(of: "{count}", with: String(count))
        }
    }
}
