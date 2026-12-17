import Foundation

/// Something the buyer checks by hand, because software can't.
public struct ManualCheck: Equatable, Identifiable, Sendable {
    public let id: String
    public let title: String
    public let detail: String
}

public enum ManualChecklist {
    public static func items(for summary: ReportSummary) -> [ManualCheck] {
        let serial = summary.serialNumber.map { "Compare \($0) with the sticker under the case and on the box." }
            ?? "Compare the serial in Apple menu › About This Mac with the sticker under the case and on the box."
        let ports = switch summary.testedPorts {
        case nil: "Not tested. On the Mac, click Test USB ports and plug your iPhone into each port."
        case 0?: "The port test ran but found none. Try again with a cable that carries data."
        case let count?: "The Mac's port test found \(count) working port\(count == 1 ? "" : "s"). "
            + "Make sure that's every port the Mac has."
        }
        return [
            ManualCheck(id: "setup", title: "Erased and set up in front of you",
                        detail: "Setup didn't ask for the previous owner's Apple ID and showed no Remote "
                            + "Management screen."),
            ManualCheck(id: "serial", title: "Serial number matches", detail: serial),
            ManualCheck(id: "coverage", title: "Apple shows the same model",
                        detail: "Enter the serial at checkcoverage.apple.com: the model must match this Mac."),
            ManualCheck(id: "ports", title: "Every USB-C port works", detail: ports),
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
    }
}
