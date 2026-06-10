import Foundation

/// A single "Did you know" fact, as stored in `facts.json`.
struct Fact: Codable, Identifiable, Equatable, Hashable {
    let id: Int
    let text: String
    let category: String
    let subcategory: String

    /// Stable key identifying a category+subcategory pair, used for preference weighting.
    var subKey: String { "\(category)|\(subcategory)" }
}
