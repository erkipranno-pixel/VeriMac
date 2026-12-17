/// Hides personal data in reports. Emails are always partly hidden; everything else only with `--redact`.
public enum Mask {
    private static let dot = "•"
    private static let dots = "•••"

    /// Keeps the last three characters so a redacted report can still be matched to a sticker.
    public static func serial(_ value: String, redact: Bool) -> String {
        guard redact else { return value }
        let visible = 3
        guard value.count > visible else { return String(repeating: dot, count: value.count) }
        return String(repeating: dot, count: value.count - visible) + value.suffix(visible)
    }

    public static func email(_ value: String, redact: Bool) -> String {
        if redact { return "\(dots)@\(dots)" }
        let parts = value.split(separator: "@", maxSplits: 1)
        let start = (parts.first ?? Substring(value)).prefix(2)
        return parts.count == 2 ? "\(start)\(dots)@\(parts[1])" : "\(start)\(dots)"
    }

    public static func name(_ value: String, redact: Bool) -> String {
        redact ? "\(value.prefix(1))\(dots)" : value
    }
}
