import SwiftUI

struct ReflectionView: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let dayKey: String

    @State private var rating: DayRating?
    @State private var mood: Mood?
    @State private var improvement = ""
    @State private var loaded = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Text("Een korte afsluiting van je dag. Dit kost ongeveer een minuut en is helemaal optioneel.")
                    .font(.subheadline).foregroundStyle(Theme.secondaryText)

                question("1. Hoe ging het vandaag?") {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(DayRating.allCases) { option in
                            choice(option.label, icon: option.systemImage, selected: rating == option) { rating = option }
                        }
                    }
                }

                question("2. Hoe voel je je?") {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(Mood.allCases) { option in
                            choice(option.label, icon: nil, selected: mood == option) { mood = option }
                        }
                    }
                }

                question("3. Wat wil je morgen beter doen?") {
                    TextField("Optioneel, bijvoorbeeld: eerder naar bed", text: $improvement, axis: .vertical)
                        .lineLimit(2...4)
                        .padding(12)
                        .background(Theme.subtle, in: RoundedRectangle(cornerRadius: 12))
                }

                Button("Opslaan") {
                    guard let rating, let mood else { return }
                    store.saveReflection(dayKey: dayKey, rating: rating, mood: mood,
                                         improvement: improvement.trimmingCharacters(in: .whitespacesAndNewlines))
                    dismiss()
                }
                .buttonStyle(PrimaryButtonStyle())
                .disabled(rating == nil || mood == nil)

                if rating == .moeilijk {
                    Text("Vandaag liep anders dan gepland. Morgen is er weer een nieuwe kans.")
                        .font(.callout.italic()).foregroundStyle(Theme.secondaryText)
                }
            }
            .padding()
        }
        .screenBackground()
        .navigationTitle("Avondreflectie")
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Sluiten") { dismiss() } }
        }
        .onAppear {
            guard !loaded, let existing = store.reflection(dayKey: dayKey) else { return }
            rating = existing.rating
            mood = existing.mood
            improvement = existing.improvement
            loaded = true
        }
    }

    private func question<Content: View>(_ title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            content()
        }
        .card()
    }

    private func choice(_ title: String, icon: String?, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 6) {
                if let icon { Image(systemName: icon).font(.title2) }
                Text(title).font(.subheadline.weight(.medium))
            }
            .frame(maxWidth: .infinity, minHeight: 56)
            .foregroundStyle(selected ? .white : Theme.text)
            .background(selected ? Theme.primary : Theme.subtle, in: RoundedRectangle(cornerRadius: 14))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
