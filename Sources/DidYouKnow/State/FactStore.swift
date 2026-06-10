import SwiftUI
import Combine

/// The engine behind the feed: holds the bundled facts, a navigable history, and the
/// weighted sampler that chooses the next fact based on the user's preferences.
final class FactStore: ObservableObject {
    @Published private(set) var history: [Fact] = []
    @Published private(set) var index: Int = 0

    let prefs = PreferenceModel()

    private let all: [Fact]
    private var seen: Set<Int>
    private static let seenFile = "seen.json"
    private static let historyCap = 200

    init() {
        all = Bundle.main.decode([Fact].self, from: "facts.json")
        seen = Set(Persistence.load([Int].self, from: Self.seenFile) ?? [])
        if let first = pick() {
            history = [first]
            index = 0
            markSeen(first)
        }
    }

    var current: Fact {
        guard !history.isEmpty else {
            return Fact(id: -1, text: "No facts available.", category: "Space", subcategory: "")
        }
        return history[index]
    }

    var canGoBack: Bool { index > 0 }

    // MARK: - Navigation

    /// Swipe up: advance to the next fact (neutral — no preference change).
    func next() { advance() }

    /// Swipe down: step back through previously seen facts.
    func previous() {
        if index > 0 { index -= 1 }
    }

    /// Swipe right: like this fact's topic, then advance to a fresh weighted pick.
    func like() {
        prefs.like(current)
        advance()
    }

    /// Swipe left: down-weight this fact's topic, then advance.
    func dislike() {
        prefs.dislike(current)
        advance()
    }

    private func advance() {
        if index < history.count - 1 {
            index += 1
        } else if let next = pick() {
            history.append(next)
            markSeen(next)
            if history.count > Self.historyCap {
                history.removeFirst(history.count - Self.historyCap)
            }
            index = history.count - 1
        }
    }

    // MARK: - Weighted selection

    private func pick() -> Fact? {
        var pool = all.filter { !seen.contains($0.id) }
        if pool.isEmpty {
            // Whole library seen — start over but avoid an immediate repeat.
            seen.removeAll()
            let currentID = history.isEmpty ? -1 : current.id
            pool = all.filter { $0.id != currentID }
        }
        guard !pool.isEmpty else { return nil }

        let total = pool.reduce(0.0) { $0 + prefs.weight(for: $1) }
        guard total > 0 else { return pool.randomElement() }

        var r = Double.random(in: 0..<total)
        for fact in pool {
            r -= prefs.weight(for: fact)
            if r < 0 { return fact }
        }
        return pool.last
    }

    private func markSeen(_ fact: Fact) {
        seen.insert(fact.id)
        Persistence.save(Array(seen), to: Self.seenFile)
    }

    // MARK: - Debug / reset

    func resetPreferences() {
        prefs.reset()
    }
}
