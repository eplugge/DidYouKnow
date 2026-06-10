import SwiftUI
import Combine

/// Tracks how much the user likes each category and subcategory.
///
/// Likes raise weights, dislikes lower them, all clamped so nothing fully disappears or
/// completely dominates. `FactStore` samples the next fact proportional to these weights.
final class PreferenceModel: ObservableObject {
    @Published private(set) var categoryWeights: [String: Double]
    @Published private(set) var subcategoryWeights: [String: Double]

    // Tuning — "gentle weighted" steering.
    private let minWeight = 0.1
    private let maxWeight = 6.0
    private let likeCategory = 1.4
    private let likeSubcategory = 1.6
    private let dislikeCategory = 0.6
    private let dislikeSubcategory = 0.5

    private struct Stored: Codable {
        var categories: [String: Double]
        var subcategories: [String: Double]
    }
    private static let fileName = "preferences.json"

    init() {
        if let stored = Persistence.load(Stored.self, from: Self.fileName) {
            categoryWeights = stored.categories
            subcategoryWeights = stored.subcategories
        } else {
            categoryWeights = [:]
            subcategoryWeights = [:]
        }
    }

    /// Combined sampling weight for a fact (category × subcategory). 1.0 is neutral.
    func weight(for fact: Fact) -> Double {
        let c = categoryWeights[fact.category] ?? 1.0
        let s = subcategoryWeights[fact.subKey] ?? 1.0
        return c * s
    }

    func categoryWeight(_ category: String) -> Double {
        categoryWeights[category] ?? 1.0
    }

    func like(_ fact: Fact) {
        adjust(fact, category: likeCategory, subcategory: likeSubcategory)
    }

    func dislike(_ fact: Fact) {
        adjust(fact, category: dislikeCategory, subcategory: dislikeSubcategory)
    }

    func reset() {
        categoryWeights = [:]
        subcategoryWeights = [:]
        persist()
    }

    private func adjust(_ fact: Fact, category: Double, subcategory: Double) {
        let c = (categoryWeights[fact.category] ?? 1.0) * category
        categoryWeights[fact.category] = clamp(c)
        let s = (subcategoryWeights[fact.subKey] ?? 1.0) * subcategory
        subcategoryWeights[fact.subKey] = clamp(s)
        persist()
    }

    private func clamp(_ value: Double) -> Double {
        min(max(value, minWeight), maxWeight)
    }

    private func persist() {
        Persistence.save(
            Stored(categories: categoryWeights, subcategories: subcategoryWeights),
            to: Self.fileName
        )
    }
}
