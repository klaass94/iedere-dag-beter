import SwiftUI

struct HabitsView: View {
    @Environment(AppStore.self) private var store
    @State private var showReflection = false
    @State private var confirmNextPhase = false

    var body: some View {
        let _ = store.revision
        let profile = store.profile
        let phase = PhaseService.phase(profile?.phase ?? 1)
        let today = store.dayStats(dayKey: store.todayKey)
        let habits = HabitService.habits(forPhase: phase.id)
        let completed = store.activities(dayKey: store.todayKey).filter { $0.status == .afgerond }
        let insights = store.reflectionInsights()
        let recentReflections = Array(store.reflections().suffix(7).reversed())
        let daysInPhase = profile.map { Calendar.app.daysBetween($0.phaseStartDate, store.now) } ?? 0

        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Fase \(phase.id) van \(PhaseService.phases.count)").font(.caption.weight(.bold)).foregroundStyle(Theme.primary)
                            Spacer()
                            Text("\(daysInPhase) dagen in deze fase").font(.caption).foregroundStyle(Theme.secondaryText)
                        }
                        Text(phase.name).font(.title2.bold())
                        Text(phase.description).font(.subheadline)
                        ForEach(phase.focus, id: \.self) { item in
                            Label(item, systemImage: "leaf").font(.subheadline)
                        }
                        HStack(spacing: 4) {
                            ForEach(PhaseService.phases) { p in
                                Capsule().fill(p.id <= phase.id ? Theme.primary : Theme.subtle).frame(height: 6)
                            }
                        }
                        .accessibilityHidden(true)
                        if store.phaseAdvanceSuggested() {
                            VStack(alignment: .leading, spacing: 8) {
                                Text("Je volgt je planning al een tijd goed. Klaar voor de volgende fase?").font(.subheadline.weight(.semibold))
                                Button("Naar fase \(phase.id + 1): \(PhaseService.phase(phase.id + 1).name)") { confirmNextPhase = true }
                                    .buttonStyle(SecondaryButtonStyle())
                            }
                            .padding(.top, 4)
                        }
                        Text("Je bepaalt zelf het tempo. Een fase duurt zo lang als jij nodig hebt; terug naar een eerdere fase kan bij Meer › Doelen en plan.")
                            .font(.footnote).foregroundStyle(Theme.secondaryText)
                    }
                    .card()

                    VStack(alignment: .leading, spacing: 10) {
                        SectionTitle(title: "Gewoontes vandaag", systemImage: "checklist")
                        ForEach(habits) { habit in
                            HStack {
                                Image(systemName: habit.systemImage).frame(width: 24).foregroundStyle(Theme.primary)
                                Text(habit.title)
                                Spacer()
                                Image(systemName: habit.isDone(today) ? "checkmark.circle.fill" : "circle")
                                    .foregroundStyle(habit.isDone(today) ? Theme.primary : Theme.secondaryText.opacity(0.5))
                            }
                            .font(.subheadline)
                            .accessibilityElement(children: .combine)
                            .accessibilityValue(habit.isDone(today) ? "gelukt" : "nog niet")
                        }
                        Text("Deze gewoontes worden automatisch bijgehouden op basis van wat je afvinkt en registreert.")
                            .font(.footnote).foregroundStyle(Theme.secondaryText)
                    }
                    .card()

                    Text(store.motivationText()).font(.callout.italic()).card()

                    VStack(alignment: .leading, spacing: 8) {
                        SectionTitle(title: "Vandaag afgerond (\(completed.count))", systemImage: "checkmark.circle")
                        if completed.isEmpty {
                            Text("Nog niets afgevinkt. Begin met het eerstvolgende moment in je planning.").font(.subheadline).foregroundStyle(Theme.secondaryText)
                        }
                        ForEach(completed) { activity in
                            Label(activity.title, systemImage: activity.category.systemImage).font(.subheadline)
                        }
                    }
                    .card()

                    VStack(alignment: .leading, spacing: 10) {
                        SectionTitle(title: "Reflecties", systemImage: "moon.stars")
                        Button(store.reflection(dayKey: store.todayKey) == nil ? "Reflectie van vandaag invullen" : "Reflectie van vandaag aanpassen") {
                            showReflection = true
                        }
                        .buttonStyle(SecondaryButtonStyle())
                        if insights.isEmpty {
                            Text("Na minimaal \(InsightService.minimumReflections) reflecties laat de app hier persoonlijke inzichten zien, alleen als er een duidelijk patroon is.")
                                .font(.footnote).foregroundStyle(Theme.secondaryText)
                        } else {
                            ForEach(insights, id: \.self) { Label($0, systemImage: "sparkles").font(.subheadline) }
                        }
                        ForEach(recentReflections) { reflection in
                            VStack(alignment: .leading, spacing: 2) {
                                Text(DayKey.date(from: reflection.dayKey).map { DutchFormat.shortDay($0) } ?? reflection.dayKey)
                                    .font(.caption).foregroundStyle(Theme.secondaryText)
                                Text("\(reflection.rating.label) · \(reflection.mood.label)").font(.subheadline)
                                if !reflection.improvement.isEmpty {
                                    Text("Morgen: \(reflection.improvement)").font(.caption).foregroundStyle(Theme.secondaryText)
                                }
                            }
                        }
                    }
                    .card()

                    HStack(spacing: 12) {
                        NavigationLink { MovementView() } label: { Banner(icon: "figure.walk", text: "Beweging") }
                        NavigationLink { SleepView() } label: { Banner(icon: "bed.double", text: "Slaap") }
                    }
                    .buttonStyle(.plain)
                }
                .padding()
            }
            .screenBackground()
            .navigationTitle("Gewoontes")
            .sheet(isPresented: $showReflection) {
                NavigationStack { ReflectionView(dayKey: store.todayKey) }
            }
            .confirmationDialog("Naar de volgende fase?", isPresented: $confirmNextPhase, titleVisibility: .visible) {
                Button("Ja, ga verder") { store.setPhase(phase.id + 1) }
                Button("Nog even niet", role: .cancel) {}
            } message: {
                Text("Je voedingsschema blijft gelijk. De nieuwe fase bepaalt welke gewoontes extra aandacht krijgen; je beweegdoel bouwt rustig verder op.")
            }
        }
    }
}

struct FactDetailView: View {
    @Environment(AppStore.self) private var store
    let fact: HealthFact

    var body: some View {
        let _ = store.revision
        let favorite = store.isFavorite(factID: fact.id)
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Label(fact.category.label, systemImage: fact.category.systemImage).font(.caption.weight(.bold)).foregroundStyle(Theme.primary)
                Text(fact.title).font(.title2.bold())
                Text(fact.explanation).font(.body)
                VStack(alignment: .leading, spacing: 6) {
                    Label("Praktische tip", systemImage: "lightbulb").font(.subheadline.bold()).foregroundStyle(Theme.accent)
                    Text(fact.tip)
                }
                .card()
                VStack(alignment: .leading, spacing: 4) {
                    Text("Bron: \(fact.source)").font(.footnote)
                    if let url = URL(string: fact.sourceURL) {
                        Link(fact.sourceURL, destination: url).font(.footnote)
                    }
                    Text(fact.verifiedOn.map { "Bron gecontroleerd op \($0)." } ?? "Gebaseerd op gepubliceerde richtlijnen van deze bron; de bronpagina is nog niet handmatig nagekeken in deze app-versie.")
                        .font(.caption).foregroundStyle(Theme.secondaryText)
                }
            }
            .padding()
        }
        .screenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { store.toggleFavorite(factID: fact.id) } label: {
                    Image(systemName: favorite ? "heart.fill" : "heart").foregroundStyle(Theme.accent)
                }
                .accessibilityLabel(favorite ? "Verwijder uit favorieten" : "Bewaar als favoriet")
            }
        }
    }
}

struct FactLibraryView: View {
    @Environment(AppStore.self) private var store
    @State private var category: FactCategory?
    @State private var onlyFavorites = false
    @State private var onlySeen = false

    var body: some View {
        let _ = store.revision
        let states = Dictionary(store.factStates().map { ($0.factID, $0) }, uniquingKeysWith: { a, _ in a })
        let facts = FactDatabase.all.filter { fact in
            (category == nil || fact.category == category)
                && (!onlyFavorites || states[fact.id]?.favorite == true)
                && (!onlySeen || states[fact.id]?.shownDayKey != nil)
        }
        List {
            Section {
                Picker("Categorie", selection: $category) {
                    Text("Alle categorieën").tag(FactCategory?.none)
                    ForEach(FactCategory.allCases) { Text($0.label).tag(FactCategory?.some($0)) }
                }
                Toggle("Alleen favorieten", isOn: $onlyFavorites)
                Toggle("Alleen eerder getoond", isOn: $onlySeen)
            } footer: {
                Text("De bibliotheek bevat nu \(FactDatabase.all.count) zorgvuldig gekozen weetjes en is eenvoudig uit te breiden.")
            }
            ForEach(facts) { fact in
                NavigationLink { FactDetailView(fact: fact) } label: {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(fact.title)
                            Text(fact.category.label).font(.caption).foregroundStyle(Theme.secondaryText)
                        }
                        Spacer()
                        if states[fact.id]?.favorite == true { Image(systemName: "heart.fill").foregroundStyle(Theme.accent) }
                    }
                }
            }
        }
        .navigationTitle("Weetjes")
    }
}
