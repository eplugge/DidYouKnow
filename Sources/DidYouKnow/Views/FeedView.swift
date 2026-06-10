import SwiftUI
import UIKit

/// Hosts the current card and turns drag gestures into navigation / preference signals.
///
/// - Swipe up    → next fact (neutral)
/// - Swipe down  → previous fact
/// - Swipe right → "more like this" (like + advance)
/// - Swipe left  → "less like this" (dislike + advance)
struct FeedView: View {
    @EnvironmentObject var store: FactStore

    @State private var drag: CGSize = .zero
    @State private var cardOpacity: Double = 1
    @State private var cardScale: Double = 1
    @State private var isAnimating = false

    private let threshold: CGFloat = 90

    private var accent: Color { CategoryStyle.accent(for: store.current.category) }

    var body: some View {
        ZStack {
            BackgroundView(accent: accent)

            FactCardView(fact: store.current, accent: accent)
                .scaleEffect(cardScale)
                .offset(drag)
                .rotationEffect(.degrees(Double(drag.width / 22)))
                .opacity(cardOpacity)
                .overlay(badges)
                .contentShape(Rectangle())
                .gesture(dragGesture)
        }
    }

    // MARK: - Swipe badges

    private var badges: some View {
        let horizontal = abs(drag.width) > abs(drag.height)
        let likeProgress = horizontal ? clamp01(Double(drag.width / 120)) : 0
        let nopeProgress = horizontal ? clamp01(Double(-drag.width / 120)) : 0
        return ZStack {
            SwipeBadge(text: "More like this", systemImage: "heart.fill", color: Color(hex: 0x16A34A))
                .opacity(likeProgress)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(.top, 96).padding(.trailing, 26)
            SwipeBadge(text: "Less like this", systemImage: "xmark", color: Color(hex: 0x475569))
                .opacity(nopeProgress)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .padding(.top, 96).padding(.leading, 26)
        }
        .allowsHitTesting(false)
    }

    // MARK: - Gesture

    private var dragGesture: some Gesture {
        DragGesture(minimumDistance: 8)
            .onChanged { value in
                guard !isAnimating else { return }
                drag = value.translation
            }
            .onEnded { value in
                guard !isAnimating else { return }
                let h = value.translation.width
                let v = value.translation.height
                if abs(h) > abs(v) {
                    if h > threshold { commit(.like) }
                    else if h < -threshold { commit(.dislike) }
                    else { springBack() }
                } else {
                    if v < -threshold { commit(.next) }
                    else if v > threshold && store.canGoBack { commit(.previous) }
                    else { springBack() }
                }
            }
    }

    private enum Action { case like, dislike, next, previous }

    private func commit(_ action: Action) {
        isAnimating = true
        haptic(for: action)

        let off: CGSize
        switch action {
        case .like:     off = CGSize(width: 680, height: drag.height)
        case .dislike:  off = CGSize(width: -680, height: drag.height)
        case .next:     off = CGSize(width: drag.width, height: -980)
        case .previous: off = CGSize(width: drag.width, height: 980)
        }

        withAnimation(.easeIn(duration: 0.26)) {
            drag = off
            cardOpacity = 0
        } completion: {
            switch action {
            case .like:     store.like()
            case .dislike:  store.dislike()
            case .next:     store.next()
            case .previous: store.previous()
            }

            var instant = Transaction()
            instant.disablesAnimations = true
            withTransaction(instant) {
                drag = .zero
                cardScale = 0.96
                cardOpacity = 0
            }
            withAnimation(.spring(response: 0.42, dampingFraction: 0.84)) {
                cardScale = 1
                cardOpacity = 1
            } completion: {
                isAnimating = false
            }
        }
    }

    private func springBack() {
        withAnimation(.spring(response: 0.35, dampingFraction: 0.7)) {
            drag = .zero
        }
    }

    private func haptic(for action: Action) {
        switch action {
        case .like, .dislike:
            UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        case .next, .previous:
            UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }

    private func clamp01(_ x: Double) -> Double { min(max(x, 0), 1) }
}

/// A floating pill shown while dragging horizontally.
private struct SwipeBadge: View {
    let text: String
    let systemImage: String
    let color: Color

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: systemImage)
            Text(text).font(.system(size: 13, weight: .bold))
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 18)
        .padding(.vertical, 11)
        .background(Capsule().fill(color))
        .shadow(color: color.opacity(0.5), radius: 12, y: 6)
    }
}
