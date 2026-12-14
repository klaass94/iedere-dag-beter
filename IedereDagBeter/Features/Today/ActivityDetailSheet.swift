import SwiftUI

struct ActivityDetailSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    let activity: DayActivity
    @State private var message: String?
    @State private var showWeight = false

    var body: some View {
        let _ = store.revision
        NavigationStack {
            List {
                Section {
                    HStack(spacing: 14) {
                        Image(systemName: activity.category.systemImage)
                            .font(.title2)
                            .frame(width: 48, height: 48)
                            .foregroundStyle(.white)
                            .background(Theme.primary, in: Circle())
                        VStack(alignment: .leading, spacing: 4) {
                            Text(activity.title).font(.headline)
                            Text("\(DutchFormat.time(activity.scheduledAt)) · \(activity.category.label) · \(activity.status.label)")
                                .font(.subheadline).foregroundStyle(Theme.secondaryText)
                        }
                    }
                    Text(activity.detail).font(.subheadline)
                    if activity.status == .uitgesteld {
                        Text("Oorspronkelijk gepland om \(DutchFormat.time(activity.plannedAt)).").font(.footnote).foregroundStyle(Theme.secondaryText)
                    }
                }

                Section {
                    Button {
                        store.setStatus(activity, activity.status == .afgerond ? .gepland : .afgerond)
                        dismiss()
                    } label: {
                        Label(primaryTitle, systemImage: activity.status == .afgerond ? "arrow.uturn.backward" : "checkmark.circle.fill")
                    }
                    if activity.status.isOpen {
                        Menu {
                            ForEach([15, 30, 60], id: \.self) { minutes in
                                Button("\(minutes) minuten") { postpone(minutes) }
                            }
                        } label: {
                            Label("Uitstellen", systemImage: "clock.arrow.circlepath")
                        }
                        Button {
                            store.setStatus(activity, .overgeslagen)
                            dismiss()
                        } label: {
                            Label("Overslaan", systemImage: "forward")
                        }
                        .foregroundStyle(Theme.secondaryText)
                    }
                    Toggle("Herinnering", isOn: Binding(
                        get: { activity.reminder },
                        set: { activity.reminder = $0; store.save(); store.scheduleNotificationRefresh() }
                    ))
                }

                if let mealID = activity.linkedMealID, let meal = store.meals(dayKey: activity.dayKey).first(where: { $0.id == mealID }) {
                    Section("Maaltijd") {
                        NavigationLink { MealDetailView(meal: meal) } label: {
                            Label("Bekijk recept", systemImage: "book")
                        }
                    }
                }
                if activity.category == .wegen {
                    Section {
                        Button { showWeight = true } label: { Label("Gewicht invoeren", systemImage: "scalemass") }
                    }
                }
                if activity.category == .weekvoorbereiding {
                    Section {
                        NavigationLink { WeekPrepView() } label: { Label("Naar weekvoorbereiding", systemImage: "calendar.badge.checkmark") }
                    }
                }
                if activity.category == .reflectie {
                    Section {
                        NavigationLink { ReflectionView(dayKey: activity.dayKey) } label: { Label("Reflectie invullen", systemImage: "moon.stars") }
                    }
                }
                if let message {
                    Section { Text(message).foregroundStyle(Theme.accent) }
                }
            }
            .navigationTitle(activity.category.label)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Klaar") { dismiss() } }
            }
            .sheet(isPresented: $showWeight) { WeightEntrySheet() }
        }
    }

    private var primaryTitle: String {
        if activity.status == .afgerond { return "Markeer als niet afgerond" }
        switch activity.category {
        case .water, .opstaan: return activity.waterMl > 0 ? "Gedronken (\(activity.waterMl) ml)" : "Afgerond"
        case .ontbijt, .lunch, .avondeten, .tussendoor: return "Maaltijd afgerond"
        case .bewegen: return "Gedaan (\(activity.movementMinutes) min)"
        default: return "Afgerond"
        }
    }

    private func postpone(_ minutes: Int) {
        do {
            try store.postpone(activity, minutes: minutes)
            dismiss()
        } catch {
            message = error.localizedDescription
        }
    }
}
