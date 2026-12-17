import AppKit
import CoreText
import VeriMacKit

/// The report as a printable document (used for PDF export).
public enum ReportDocument {
    public static func attributedString(for report: Report, ports: [TestedPort]?) -> NSAttributedString {
        let document = NSMutableAttributedString()

        func add(_ text: String, size: CGFloat = 11, bold: Bool = false, color: NSColor = .black, after: CGFloat = 3) {
            let style = NSMutableParagraphStyle()
            style.paragraphSpacing = after
            let font = bold ? NSFont.boldSystemFont(ofSize: size) : NSFont.systemFont(ofSize: size)
            document.append(NSAttributedString(string: text + "\n", attributes: [
                .font: font, .foregroundColor: color, .paragraphStyle: style,
            ]))
        }

        add("VeriMac report", size: 20, bold: true, after: 6)
        let facts = [
            report.model,
            report.macOSVersion.map { "macOS \($0)" },
            report.serialNumber.map { "Serial \($0)" },
            formatted(report.generatedAt),
            report.deepScan ? "Full scan" : "Standard scan (without admin password)",
        ]
        add(facts.compactMap { $0 }.joined(separator: " · "), size: 10, color: .darkGray, after: 12)
        add("\(report.verdict.symbol) \(report.verdict.headline)", size: 15, bold: true,
            color: color(for: report.verdict.status), after: 14)

        for status in Status.displayOrder {
            let findings = report.findings(with: status)
            guard !findings.isEmpty else { continue }
            add("\(status.symbol) \(status.heading) (\(findings.count))", size: 13, bold: true,
                color: color(for: status), after: 6)
            for finding in findings {
                if status == .good {
                    add("\(finding.title): \(finding.summary)", after: 2)
                    continue
                }
                add(finding.title, bold: true, after: 1)
                add(finding.summary, after: 1)
                for detail in finding.details { add("• \(detail)", size: 10, color: .darkGray, after: 1) }
                if let advice = finding.advice { add("→ \(advice)", size: 10, color: color(for: status), after: 1) }
                add("", size: 4)
            }
            add("", size: 6)
        }

        add("USB PORTS", size: 13, bold: true, after: 6)
        switch ports {
        case nil:
            add("USB ports: not tested.")
        case let ports? where ports.isEmpty:
            add("USB ports: the test ran, but no device was detected.")
        case let ports?:
            for port in ports { add(port.line, after: 2) }
        }
        add("", size: 6)
        add(Report.manualChecksReminder, size: 9, color: .gray)
        return document
    }

    /// A4 pages, text flowing from page to page.
    public static func pdfData(for report: Report, ports: [TestedPort]?) -> Data {
        pdfData(from: attributedString(for: report, ports: ports))
    }

    static func pdfData(from text: NSAttributedString, pageSize: CGSize = CGSize(width: 595, height: 842),
                        margin: CGFloat = 50) -> Data {
        let data = NSMutableData()
        var mediaBox = CGRect(origin: .zero, size: pageSize)
        guard let consumer = CGDataConsumer(data: data as CFMutableData),
              let context = CGContext(consumer: consumer, mediaBox: &mediaBox, nil) else { return Data() }

        let framesetter = CTFramesetterCreateWithAttributedString(text as CFAttributedString)
        let textArea = CGPath(rect: mediaBox.insetBy(dx: margin, dy: margin), transform: nil)
        var position = 0
        repeat {
            context.beginPDFPage(nil)
            let frame = CTFramesetterCreateFrame(framesetter, CFRange(location: position, length: 0), textArea, nil)
            CTFrameDraw(frame, context)
            context.endPDFPage()
            let shown = CTFrameGetVisibleStringRange(frame).length
            if shown == 0 { break }
            position += shown
        } while position < text.length
        context.closePDF()
        return data as Data
    }

    private static func color(for status: Status) -> NSColor {
        switch status {
        case .problem: NSColor(srgbRed: 0.75, green: 0.1, blue: 0.1, alpha: 1)
        case .attention: NSColor(srgbRed: 0.7, green: 0.42, blue: 0, alpha: 1)
        case .unverified: NSColor(srgbRed: 0.1, green: 0.35, blue: 0.7, alpha: 1)
        case .good: NSColor(srgbRed: 0.1, green: 0.5, blue: 0.2, alpha: 1)
        }
    }

    private static func formatted(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }
}
