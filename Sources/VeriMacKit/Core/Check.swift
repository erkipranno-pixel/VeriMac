import Foundation

/// One thing the scanner verifies.
public protocol Check {
    /// Stable identifier, also used in the JSON report.
    var id: String { get }
    /// Short name shown to the buyer, e.g. while the check runs.
    var title: String { get }
    /// Returns nil when the check doesn't apply to this Mac
    /// (for example, a firmware password on a Mac with an Apple chip).
    func run(in context: CheckContext) -> Finding?
}
