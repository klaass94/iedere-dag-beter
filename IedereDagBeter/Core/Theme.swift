import SwiftUI
import UIKit

enum Theme {
    static let primary = Color(light: 0x6D9F7A, dark: 0x8DBE94)      // zachtgroen
    static let sage = Color(light: 0x9CAF88, dark: 0xA3B592)         // saliegroen
    static let background = Color(light: 0xFAF7F2, dark: 0x141618)  // warm wit
    static let card = Color(light: 0xFFFFFF, dark: 0x1F2326)
    static let accent = Color(light: 0xE9965A, dark: 0xF2AE7C)       // zacht oranje
    static let text = Color(light: 0x33373B, dark: 0xECEDEE)         // donkergrijs
    static let secondaryText = Color(light: 0x6B7177, dark: 0xA3A9AF)
    static let water = Color(light: 0x5FA2CC, dark: 0x7DB8DE)
    static let subtle = Color(light: 0xEFEBE4, dark: 0x2A2F33)

    static let cornerRadius: CGFloat = 20
}

extension Color {
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255,
                  green: CGFloat((hex >> 8) & 0xFF) / 255,
                  blue: CGFloat(hex & 0xFF) / 255,
                  alpha: 1)
    }
}

// MARK: - Kaarten

struct CardModifier: ViewModifier {
    var padding: CGFloat = 16
    func body(content: Content) -> some View {
        content
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.card, in: RoundedRectangle(cornerRadius: Theme.cornerRadius, style: .continuous))
            .shadow(color: .black.opacity(0.05), radius: 10, x: 0, y: 4)
    }
}

extension View {
    func card(padding: CGFloat = 16) -> some View { modifier(CardModifier(padding: padding)) }

    func screenBackground() -> some View {
        background(Theme.background.ignoresSafeArea())
    }
}

struct SectionTitle: View {
    let title: String
    var systemImage: String?
    var body: some View {
        HStack(spacing: 8) {
            if let systemImage {
                Image(systemName: systemImage).foregroundStyle(Theme.primary)
            }
            Text(title).font(.headline).foregroundStyle(Theme.text)
            Spacer()
        }
        .accessibilityAddTraits(.isHeader)
    }
}

// MARK: - Voortgangsring

struct ProgressRing: View {
    var progress: Double
    var color: Color = Theme.primary
    var lineWidth: CGFloat = 10

    var body: some View {
        ZStack {
            Circle().stroke(color.opacity(0.18), lineWidth: lineWidth)
            Circle()
                .trim(from: 0, to: min(max(progress, 0), 1))
                .stroke(color, style: StrokeStyle(lineWidth: lineWidth, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.easeOut(duration: 0.6), value: progress)
        }
        .accessibilityElement()
        .accessibilityValue("\(Int((min(max(progress, 0), 1)) * 100)) procent")
    }
}

// MARK: - Knoppen

struct PrimaryButtonStyle: ButtonStyle {
    var color: Color = Theme.primary
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.headline)
            .frame(maxWidth: .infinity, minHeight: 52)
            .foregroundStyle(.white)
            .background(color.opacity(configuration.isPressed ? 0.8 : 1), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.15), value: configuration.isPressed)
    }
}

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .frame(maxWidth: .infinity, minHeight: 44)
            .foregroundStyle(Theme.primary)
            .background(Theme.primary.opacity(configuration.isPressed ? 0.2 : 0.12), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

struct Pill: View {
    let text: String
    var color: Color = Theme.sage
    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .foregroundStyle(color)
            .background(color.opacity(0.15), in: Capsule())
    }
}

struct EmptyStateView: View {
    let systemImage: String
    let title: String
    let message: String
    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: systemImage).font(.largeTitle).foregroundStyle(Theme.sage)
            Text(title).font(.headline)
            Text(message).font(.subheadline).foregroundStyle(Theme.secondaryText).multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(24)
    }
}

/// Eenvoudige tijdkiezer op basis van "minuten na middernacht".
struct MinutesPicker: View {
    let title: String
    @Binding var minutes: Int

    var body: some View {
        DatePicker(title, selection: Binding(
            get: { Calendar.app.date(on: Date(), minutes: minutes) },
            set: { minutes = Calendar.app.minutesOfDay($0) }
        ), displayedComponents: .hourAndMinute)
    }
}
