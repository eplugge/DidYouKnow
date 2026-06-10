import SwiftUI

/// The full-screen card: "Did you know" header, the fact in editorial serif, and a
/// category·subcategory pill with a subtle gesture-hint row. Purely presentational.
struct FactCardView: View {
    let fact: Fact
    let accent: Color
    @Environment(\.colorScheme) private var scheme

    private var ink: Color { scheme == .dark ? Color(hex: 0xF4F4F7) : Color(hex: 0x16181F) }
    private var inkSoft: Color { scheme == .dark ? Color(hex: 0xAEB0BD) : Color(hex: 0x5B5E6B) }
    private var inkFaint: Color { scheme == .dark ? Color(hex: 0x6B6E7E) : Color(hex: 0x9A9DA9) }

    var body: some View {
        VStack(spacing: 0) {
            header
            Spacer(minLength: 20)
            Text(fact.text)
                .font(.system(size: 30, weight: .medium, design: .serif))
                .multilineTextAlignment(.center)
                .lineSpacing(6)
                .foregroundStyle(ink)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 20)
            footer
        }
        .padding(.horizontal, 40)
        .padding(.top, 78)
        .padding(.bottom, 46)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var header: some View {
        HStack(spacing: 10) {
            Circle().fill(accent).frame(width: 7, height: 7)
            Text("DID YOU KNOW")
                .font(.system(size: 13, weight: .bold))
                .tracking(4)
                .foregroundStyle(accent)
        }
    }

    private var footer: some View {
        VStack(spacing: 16) {
            HStack(spacing: 9) {
                Text(fact.category.uppercased())
                    .foregroundStyle(accent)
                Text("·").foregroundStyle(accent.opacity(0.5))
                Text(fact.subcategory.uppercased())
                    .foregroundStyle(inkSoft)
            }
            .font(.system(size: 11.5, weight: .bold))
            .tracking(1.4)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 16)
            .padding(.vertical, 9)
            .background(
                Capsule()
                    .fill(accent.opacity(scheme == .dark ? 0.12 : 0.08))
                    .overlay(
                        Capsule().stroke(accent.opacity(scheme == .dark ? 0.30 : 0.22), lineWidth: 1)
                    )
            )

            HStack(spacing: 16) {
                hint("arrow.up", "next")
                hint("arrow.down", "back")
                hint("arrow.right", "more")
                hint("arrow.left", "less")
            }
            .foregroundStyle(inkFaint)
        }
    }

    private func hint(_ symbol: String, _ label: String) -> some View {
        HStack(spacing: 4) {
            Image(systemName: symbol).font(.system(size: 9, weight: .bold))
            Text(label.uppercased())
                .font(.system(size: 10, weight: .semibold))
                .tracking(0.8)
        }
    }
}
