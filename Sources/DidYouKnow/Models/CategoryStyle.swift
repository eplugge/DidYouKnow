import SwiftUI

/// Per-category accent colors. Each category drives the card's accent and background glow.
enum CategoryStyle {
    static let accents: [String: UInt] = [
        "Space": 0x6D5EFC,
        "Ocean": 0x0EA5A4,
        "History": 0xB4791F,
        "Biology": 0x1AA563,
        "Human Body": 0xE5446D,
        "Technology": 0x2F6BF5,
        "Food": 0xEF6A2A,
        "Animals": 0x5FA520,
        "Geography": 0x0A93D6,
        "Language": 0x8257E6,
        "Psychology": 0xD63C93,
        "Physics": 0x0E9BB0,
    ]

    static func accent(for category: String) -> Color {
        Color(hex: accents[category] ?? 0x6D5EFC)
    }
}
