import SwiftUI
import UIKit
import UserNotifications

struct MoreView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let _ = store.revision
        NavigationStack {
            List {
                if let profile = store.profile {
                    Section("Persoonlijk") {
                        NavigationLink { SettingsForm(title: "Persoonlijke gegevens") { PersonalFormSection(profile: profile) } } label: {
                            Label("Persoonlijk profiel", systemImage: "person.crop.circle")
                        }
                        NavigationLink { PlanSettingsView() } label: { Label("Doelen en plan", systemImage: "target") }
                        NavigationLink { SettingsForm(title: "Dagritme en werk") { RhythmFormSection(profile: profile) } } label: {
                            Label("Dagritme en werktijden", systemImage: "clock")
                        }
                        NavigationLink { SettingsForm(title: "Beweging") { ActivityFormSection(profile: profile) } } label: {
                            Label("Beweging", systemImage: "figure.walk")
                        }
                        NavigationLink { FoodSettingsView() } label: { Label("Voedingsvoorkeuren en allergieën", systemImage: "fork.knife") }
                        NavigationLink { SettingsForm(title: "Gezondheid") { HealthFormSection(profile: profile) } } label: {
                            Label("Gezondheidsgegevens", systemImage: "heart.text.square")
                        }
                    }
                    Section("App") {
                        NavigationLink { NotificationSettingsView() } label: { Label("Notificaties", systemImage: "bell") }
                        NavigationLink { HealthKitSettingsView() } label: { Label("Apple Gezondheid", systemImage: "heart") }
                        NavigationLink { FactLibraryView() } label: { Label("Weetjesbibliotheek", systemImage: "lightbulb") }
                        Picker(selection: Binding(get: { profile.appearance }, set: { profile.appearance = $0; store.save() })) {
                            ForEach(AppearanceMode.allCases) { Text($0.label).tag($0) }
                        } label: {
                            Label("Weergave", systemImage: "circle.lefthalf.filled")
                        }
                    }
                    Section("Privacy en gegevens") {
                        NavigationLink { PrivacyView() } label: { Label("Privacy, export en verwijderen", systemImage: "lock.shield") }
                    }
                }
                Section {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("iedere dag beter").font(.headline)
                        Text("Je hoeft niet alles tegelijk te veranderen. Iedere dag een beetje beter.").font(.footnote).foregroundStyle(Theme.secondaryText)
                        Text("Deze app geeft algemene leefstijlbegeleiding en vervangt geen advies van een arts of diëtist.").font(.caption).foregroundStyle(Theme.secondaryText)
                    }
                }
            }
            .navigationTitle("Meer")
        }
    }
}

/// Formulier dat wijzigingen direct opslaat en bij verlaten de planning bijwerkt.
struct SettingsForm<Content: View>: View {
    @Environment(AppStore.self) private var store
    let title: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        Form { content() }
            .navigationTitle(title)
            .onDisappear { store.profileDidChange() }
    }
}

struct PlanSettingsView: View {
    @Environment(AppStore.self) private var store
    @State private var pendingTarget: Int?
    @State private var showCalculation = false

    var body: some View {
        let _ = store.revision
        if let profile = store.profile, let plan = store.currentPlan() {
            Form {
                GoalFormSection(profile: profile)

                Section {
                    LabeledContent("Huidige dagrichtlijn", value: "\(profile.calorieTarget) kcal")
                    LabeledContent("Berekend op basis van je actuele gegevens", value: "\(plan.calorieTarget) kcal")
                    if plan.calorieTarget != profile.calorieTarget {
                        Button("Nieuwe berekening overnemen") { pendingTarget = plan.calorieTarget }
                    }
                    ForEach(plan.messages, id: \.self) { Text($0).font(.footnote) }
                    if let warning = plan.targetDateWarning { Text(warning).font(.footnote).foregroundStyle(Theme.accent) }
                    DisclosureGroup("Hoe is dit berekend?", isExpanded: $showCalculation) {
                        ForEach(plan.calculationSteps, id: \.self) { Text($0).font(.footnote) }
                    }
                } header: {
                    Text("Energie")
                } footer: {
                    Text("De app verandert je dagrichtlijn nooit zonder jouw toestemming. Bij overnemen worden alleen de portiegroottes van je weekmenu aangepast.")
                }

                Section {
                    Stepper("Drinkdoel: \(DutchFormat.liters(profile.waterTargetMl))", value: Binding(
                        get: { profile.waterTargetMl },
                        set: { profile.waterTargetMl = $0; profile.waterTargetCustomized = true }
                    ), in: 1000...3500, step: 250)
                    Button("Terug naar persoonlijk voorstel (\(DutchFormat.liters(plan.waterTargetMl)))") {
                        profile.waterTargetMl = plan.waterTargetMl
                        profile.waterTargetCustomized = false
                    }
                } header: {
                    Text("Drinken")
                } footer: {
                    Text(profile.hasFluidRestriction ? "Je hebt een vochtbeperking aangegeven: volg het advies van je arts." : "Het voorstel is afgestemd op je activiteit en werk.")
                }

                Section("Leefstijlfase") {
                    Picker("Huidige fase", selection: Binding(get: { profile.phase }, set: { store.setPhase($0) })) {
                        ForEach(PhaseService.phases) { Text("\($0.id). \($0.name)").tag($0.id) }
                    }
                }
            }
            .navigationTitle("Doelen en plan")
            .onDisappear { store.profileDidChange() }
            .confirmationDialog("Dagrichtlijn aanpassen?", isPresented: Binding(get: { pendingTarget != nil }, set: { if !$0 { pendingTarget = nil } }), titleVisibility: .visible) {
                Button("Overnemen en porties aanpassen") {
                    if let target = pendingTarget {
                        profile.calorieTarget = target
                        store.save()
                        store.rescalePortions(weekKey: store.currentWeekKey)
                        if store.menu(weekKey: store.nextWeekKey) != nil { store.rescalePortions(weekKey: store.nextWeekKey) }
                    }
                    pendingTarget = nil
                }
                Button("Annuleer", role: .cancel) { pendingTarget = nil }
            } message: {
                Text("Je goedgekeurde weekmenu houdt dezelfde recepten; alleen de portiegroottes en je boodschappenlijst veranderen.")
            }
        } else {
            EmptyStateView(systemImage: "person.crop.circle.badge.questionmark", title: "Geen profiel", message: AppError.missingProfile.localizedDescription)
        }
    }
}

struct FoodSettingsView: View {
    @Environment(AppStore.self) private var store
    @State private var conflicts = 0
    @State private var showConflicts = false

    var body: some View {
        if let profile = store.profile {
            Form {
                FoodFormSection(profile: profile)
                Section {
                    Button("Wijzigingen toepassen") { check() }
                } footer: {
                    Text("De app controleert of je weekmenu nog past bij je voorkeuren en vraagt eerst toestemming voordat iets verandert.")
                }
            }
            .navigationTitle("Voeding")
            .onDisappear { check() }
            .alert("Weekmenu aanpassen?", isPresented: $showConflicts) {
                Button("Vervang deze maaltijden") {
                    let replaced = store.replaceConflictingMeals()
                    if replaced < conflicts {
                        store.errorMessage = "\(conflicts - replaced) maaltijd(en) konden niet worden vervangen. Probeer 'Weekmenu vernieuwen'."
                    }
                }
                Button("Niet nu", role: .cancel) {}
            } message: {
                Text("\(conflicts) geplande maaltijd(en) passen niet meer bij je gewijzigde voorkeuren of allergieën. Wil je ze laten vervangen?")
            }
        }
    }

    private func check() {
        store.save()
        if store.menu(weekKey: store.currentWeekKey)?.approved == true || store.menu(weekKey: store.nextWeekKey)?.approved == true {
            for week in [store.currentWeekKey, store.nextWeekKey] { store.rebuildShoppingList(weekKey: week) }
        }
        let count = store.conflictingMeals().count
        if count > 0 {
            conflicts = count
            showConflicts = true
        }
        store.profileDidChange()
    }
}

struct NotificationSettingsView: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        if let profile = store.profile {
            NotificationSettingsForm(p: profile)
        }
    }
}

private struct NotificationSettingsForm: View {
    @Environment(AppStore.self) private var store
    @Bindable var p: UserProfile

    var body: some View {
            Form {
                Section {
                    switch store.notificationStatus {
                    case .authorized, .provisional, .ephemeral:
                        Label("Meldingen staan aan", systemImage: "checkmark.circle.fill").foregroundStyle(Theme.primary)
                    case .denied:
                        VStack(alignment: .leading, spacing: 6) {
                            Label("Meldingen zijn uitgeschakeld", systemImage: "bell.slash").foregroundStyle(Theme.accent)
                            Text("Zet meldingen aan via Instellingen › Meldingen › iedere dag beter. Zonder meldingen werkt de app wel, maar krijg je geen herinneringen.")
                                .font(.footnote)
                            Button("Open Instellingen") {
                                if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
                            }
                        }
                    default:
                        Button("Meldingen toestaan") { Task { await store.requestNotificationPermission(); await store.refreshNotifications() } }
                    }
                }
                Section("Herinneringen") {
                    Toggle("Maaltijden", isOn: $p.notifyMeals)
                    Toggle("Tussendoortjes", isOn: $p.notifySnacks)
                    Toggle("Water drinken", isOn: $p.notifyWater)
                    Toggle("Bewegen", isOn: $p.notifyMovement)
                    Toggle("Dagelijkse motivatie", isOn: $p.notifyMotivation)
                    Toggle("Avondreflectie", isOn: $p.notifyReflection)
                    Toggle("Avondroutine (rustiger aan doen)", isOn: $p.notifySleep)
                    Toggle("Wekelijkse voorbereiding", isOn: $p.notifyWeekPrep)
                    Toggle("Gewichtsregistratie", isOn: $p.notifyWeight)
                }
                Section {
                    Toggle("Stilteperiode", isOn: $p.quietHoursEnabled)
                    Toggle("Avondreflectie in planning", isOn: $p.reflectionEnabled)
                } footer: {
                    Text("Tijdens de stilteperiode (vanaf 30 minuten voor bedtijd tot je wektijd) stuurt de app geen meldingen. De app plant steeds de komende dagen vooruit; open de app af en toe om de planning bij te werken.")
                }
            }
            .navigationTitle("Notificaties")
            .onDisappear { store.profileDidChange() }
            .task {
                store.notificationStatus = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
            }
    }
}

struct HealthKitSettingsView: View {
    @Environment(AppStore.self) private var store
    @State private var status: String?
    @State private var steps: Int?
    @State private var latestWeight: (date: Date, kg: Double)?

    var body: some View {
        if let profile = store.profile {
            Form {
                Section {
                    Text("Koppel optioneel met Apple Gezondheid om je stappen te zien en je gewicht te delen. De app werkt ook prima zonder.")
                        .font(.subheadline)
                    if HealthService.isAvailable {
                        Toggle("Apple Gezondheid gebruiken", isOn: Binding(
                            get: { profile.healthKitEnabled },
                            set: { enabled in
                                if enabled { Task { await enable() } } else { profile.healthKitEnabled = false; store.save() }
                            }
                        ))
                    } else {
                        Text(HealthServiceError.unavailable.localizedDescription).foregroundStyle(Theme.accent)
                    }
                    if let status { Text(status).font(.footnote).foregroundStyle(Theme.accent) }
                }
                if profile.healthKitEnabled {
                    Section("Vandaag") {
                        LabeledContent("Stappen", value: steps.map(String.init) ?? "–")
                        if let latestWeight {
                            LabeledContent("Laatste gewicht in Gezondheid", value: "\(DutchFormat.kg(latestWeight.kg)) · \(DutchFormat.shortDay(latestWeight.date))")
                            Button("Overnemen in de app") {
                                do { try store.addWeight(kg: latestWeight.kg, date: latestWeight.date) } catch { status = error.localizedDescription }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Apple Gezondheid")
            .task { await load() }
        }
    }

    private func enable() async {
        do {
            try await HealthService.shared.requestAuthorization()
            store.profile?.healthKitEnabled = true
            store.save()
            status = nil
            await load()
        } catch {
            status = error.localizedDescription
        }
    }

    private func load() async {
        guard store.profile?.healthKitEnabled == true else { return }
        steps = try? await HealthService.shared.stepsToday()
        latestWeight = (try? await HealthService.shared.latestWeight()) ?? nil
    }
}

struct PrivacyView: View {
    @Environment(AppStore.self) private var store
    @State private var exportURL: URL?
    @State private var confirmDelete = false
    @State private var confirmDeleteFinal = false

    var body: some View {
        Form {
            Section {
                Label("Alle gegevens staan alleen op deze iPhone", systemImage: "iphone")
                Label("Geen account, geen cloud, geen tracking of analytics", systemImage: "eye.slash")
                Label("Geen internetverbinding nodig", systemImage: "wifi.slash")
                Label("Gegevens zijn versleuteld opgeslagen via iOS-gegevensbescherming", systemImage: "lock")
            }
            if let profile = store.profile {
                Section {
                    Toggle("Vergrendel met Face ID / toegangscode", isOn: Binding(
                        get: { profile.appLockEnabled },
                        set: { enabled in
                            Task {
                                var allowed = true
                                if enabled { allowed = await AppLock.authenticate() }
                                if allowed {
                                    profile.appLockEnabled = enabled
                                    store.save()
                                }
                            }
                        }
                    ))
                    .disabled(!AppLock.isAvailable)
                } footer: {
                    Text(AppLock.isAvailable ? "De app vraagt om ontgrendeling wanneer je hem opent." : "Stel eerst een toegangscode in op je iPhone om vergrendeling te gebruiken.")
                }
            }
            Section {
                Button("Exporteer mijn gegevens (JSON)") {
                    do { exportURL = try store.exportData() } catch { store.errorMessage = error.localizedDescription }
                }
                if let exportURL {
                    ShareLink(item: exportURL) { Label("Deel of bewaar het exportbestand", systemImage: "square.and.arrow.up") }
                }
            } footer: {
                Text("Het exportbestand bevat al je persoonlijke gegevens. Bewaar het op een veilige plek.")
            }
            Section {
                Button("Alle gegevens verwijderen", role: .destructive) { confirmDelete = true }
            } footer: {
                Text("Verwijdert je profiel, planning, registraties en herinneringen definitief van deze iPhone.")
            }
        }
        .navigationTitle("Privacy")
        .confirmationDialog("Alle gegevens verwijderen?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Ja, verwijder alles", role: .destructive) { confirmDeleteFinal = true }
            Button("Annuleer", role: .cancel) {}
        } message: {
            Text("Dit kan niet ongedaan worden gemaakt. Maak eventueel eerst een export.")
        }
        .alert("Weet je het zeker?", isPresented: $confirmDeleteFinal) {
            Button("Definitief verwijderen", role: .destructive) { store.deleteAllData() }
            Button("Annuleer", role: .cancel) {}
        } message: {
            Text("Al je gegevens worden van deze iPhone verwijderd en je begint opnieuw met de intake.")
        }
    }
}
