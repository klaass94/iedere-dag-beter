import SwiftUI

struct TodayView: View {
    @Environment(AppStore.self) private var store
    @State private var selectedActivity: DayActivity?
    @State private var showReflection = false

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 60)) { context in
                content(now: context.date)
            }
            .screenBackground()
            .navigationTitle("Vandaag")
            .navigationBarTitleDisplayMode(.inline)
            .sheet(item: $selectedActivity) { activity in
                ActivityDetailSheet(activity: activity)
                    .presentationDetents([.medium, .large])
            }
            .sheet(isPresented: $showReflection) {
                NavigationStack { ReflectionView(dayKey: store.todayKey) }
            }
            .onChange(of: store.focusActivityID) { _, id in
                guard let id, let activity = store.activities(dayKey: store.todayKey).first(where: { $0.id == id }) else { return }
                selectedActivity = activity
                store.focusActivityID = nil
            }
        }
    }

    @ViewBuilder
    private func content(now: Date) -> some View {
        let _ = store.revision
        let dayKey = store.todayKey
        let activities = store.activities(dayKey: dayKey)
        let stats = store.dayStats(dayKey: dayKey)
        let nowNext = store.currentAndNext(dayKey: dayKey)
        let current = nowNext.current
        let next = nowNext.next
        let profile = store.profile

        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                GreetingHeader(name: profile?.firstName ?? "", now: now)

                if let milestone = store.newMilestone {
                    MilestoneBanner(milestone: milestone) { store.newMilestone = nil }
                }

                if store.menu(weekKey: store.currentWeekKey)?.approved == false {
                    NavigationLink {
                        WeekMenuView(weekKey: store.currentWeekKey)
                    } label: {
                        Banner(icon: "checkmark.circle", text: "Je weekmenu staat klaar. Bekijk en keur het goed.", color: Theme.accent)
                    }
                    .buttonStyle(.plain)
                }

                if let profile, Calendar.app.component(.weekday, from: now) == profile.prepWeekday {
                    NavigationLink { WeekPrepView() } label: {
                        Banner(icon: "calendar.badge.checkmark", text: "Het is voorbereidingsdag: bekijk je week en zet je nieuwe menu klaar.", color: Theme.primary)
                    }
                    .buttonStyle(.plain)
                }

                NowNextCard(current: current, next: next) { activity in
                    selectedActivity = activity
                } onComplete: { activity in
                    withAnimation { store.setStatus(activity, .afgerond) }
                }

                DayProgressCard(stats: stats)

                WaterQuickCard(total: stats.waterMl, target: stats.waterTargetMl)

                DayOverviewCard(dayKey: dayKey, phase: profile?.phase ?? 1, movementTarget: stats.movementTargetMinutes)

                if let fact = store.factOfToday() {
                    NavigationLink { FactDetailView(fact: fact) } label: { FactCard(fact: fact) }
                        .buttonStyle(.plain)
                }

                Text(store.motivationText())
                    .font(.callout.italic())
                    .foregroundStyle(Theme.text)
                    .card()

                VStack(alignment: .leading, spacing: 4) {
                    SectionTitle(title: "Dagplanning", systemImage: "list.bullet")
                    if activities.isEmpty {
                        EmptyStateView(systemImage: "calendar", title: "Nog geen planning", message: "Je planning wordt gemaakt zodra je profiel compleet is.")
                    }
                    ForEach(activities) { activity in
                        TimelineRow(activity: activity, isCurrent: activity.id == current?.id, now: now) {
                            withAnimation {
                                store.setStatus(activity, activity.status == .afgerond ? .gepland : .afgerond)
                            }
                        } onOpen: {
                            if activity.category == .reflectie { showReflection = true } else { selectedActivity = activity }
                        }
                    }
                }
                .card(padding: 12)
            }
            .padding()
        }
    }
}

// MARK: - Onderdelen

struct GreetingHeader: View {
    let name: String
    let now: Date

    var body: some View {
        let hour = Calendar.app.component(.hour, from: now)
        let greeting = hour < 12 ? "Goedemorgen" : (hour < 18 ? "Goedemiddag" : "Goedenavond")
        let icon = hour < 12 ? "☀️" : (hour < 18 ? "🌤️" : "🌙")
        VStack(alignment: .leading, spacing: 4) {
            Text("\(greeting)\(name.isEmpty ? "" : " \(name)") \(icon)")
                .font(.largeTitle.bold())
                .foregroundStyle(Theme.text)
            Text(hour < 12 ? "Dit staat vandaag voor je klaar." : DutchFormat.dayTitle(now).capitalized)
                .font(.title3)
                .foregroundStyle(Theme.secondaryText)
        }
        .accessibilityElement(children: .combine)
    }
}

struct Banner: View {
    let icon: String
    let text: String
    var color: Color = Theme.primary

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon).font(.title3).foregroundStyle(color)
            Text(text).font(.subheadline.weight(.medium)).foregroundStyle(Theme.text).multilineTextAlignment(.leading)
            Spacer()
            Image(systemName: "chevron.right").foregroundStyle(Theme.secondaryText)
        }
        .card()
    }
}

struct MilestoneBanner: View {
    let milestone: MilestoneKind
    let onDismiss: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: milestone.systemImage).font(.title).foregroundStyle(Theme.accent)
            VStack(alignment: .leading, spacing: 2) {
                Text("Mijlpaal: \(milestone.title)").font(.headline)
                Text(milestone.detail).font(.subheadline).foregroundStyle(Theme.secondaryText)
            }
            Spacer()
            Button { onDismiss() } label: { Image(systemName: "xmark").foregroundStyle(Theme.secondaryText) }
                .accessibilityLabel("Sluiten")
        }
        .card()
        .transition(.scale.combined(with: .opacity))
    }
}

struct NowNextCard: View {
    let current: DayActivity?
    let next: DayActivity?
    let onOpen: (DayActivity) -> Void
    let onComplete: (DayActivity) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Button {
                if let target = current ?? next { onOpen(target) }
            } label: {
                Label("Wat moet ik nu doen?", systemImage: "hand.point.right.fill")
            }
            .buttonStyle(PrimaryButtonStyle())
            .disabled(current == nil && next == nil)

            if let current {
                activityLine(label: "Nu", activity: current, highlight: true)
            }
            if let next {
                activityLine(label: "Hierna", activity: next, highlight: current == nil)
            }
            if current == nil && next == nil {
                Text("Alles voor vandaag staat erop. Rust lekker uit.")
                    .foregroundStyle(Theme.secondaryText)
            }
        }
        .card()
    }

    private func activityLine(label: String, activity: DayActivity, highlight: Bool) -> some View {
        HStack(spacing: 12) {
            Image(systemName: activity.category.systemImage)
                .font(.title3)
                .frame(width: 40, height: 40)
                .foregroundStyle(highlight ? .white : Theme.primary)
                .background(highlight ? Theme.primary : Theme.primary.opacity(0.12), in: Circle())
            VStack(alignment: .leading, spacing: 2) {
                Text("\(label) · \(DutchFormat.time(activity.scheduledAt))").font(.caption.weight(.semibold)).foregroundStyle(Theme.secondaryText)
                Text(activity.title).font(.headline).foregroundStyle(Theme.text)
            }
            Spacer()
            Button { onComplete(activity) } label: {
                Image(systemName: "checkmark.circle").font(.title2).foregroundStyle(Theme.primary)
            }
            .accessibilityLabel("Markeer \(activity.title) als afgerond")
        }
        .contentShape(Rectangle())
        .onTapGesture { onOpen(activity) }
    }
}

struct DayProgressCard: View {
    let stats: DayStats

    var body: some View {
        HStack(spacing: 20) {
            ZStack {
                ProgressRing(progress: stats.adherence, lineWidth: 12)
                VStack(spacing: 0) {
                    Text("\(stats.completedActivities)").font(.title2.bold())
                    Text("van \(stats.plannedActivities)").font(.caption).foregroundStyle(Theme.secondaryText)
                }
            }
            .frame(width: 92, height: 92)
            VStack(alignment: .leading, spacing: 8) {
                Text("Vandaag bereikt").font(.headline)
                metric("fork.knife", "\(stats.mainMealsCompleted) van 3 maaltijden")
                metric("drop.fill", "\(DutchFormat.liters(stats.waterMl)) van \(DutchFormat.liters(stats.waterTargetMl))")
                metric("figure.walk", "\(stats.movementMinutes) van \(stats.movementTargetMinutes) min bewegen")
            }
            Spacer(minLength: 0)
        }
        .card()
        .accessibilityElement(children: .combine)
    }

    private func metric(_ icon: String, _ text: String) -> some View {
        Label(text, systemImage: icon).font(.subheadline).foregroundStyle(Theme.text)
    }
}

struct WaterQuickCard: View {
    @Environment(AppStore.self) private var store
    let total: Int
    let target: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            NavigationLink { WaterView() } label: {
                HStack {
                    SectionTitle(title: "Water", systemImage: "drop.fill")
                    Text("\(DutchFormat.liters(total)) / \(DutchFormat.liters(target))").foregroundStyle(Theme.secondaryText)
                    Image(systemName: "chevron.right").foregroundStyle(Theme.secondaryText)
                }
            }
            .buttonStyle(.plain)
            ProgressView(value: Double(min(total, target)), total: Double(max(target, 1)))
                .tint(Theme.water)
            HStack(spacing: 8) {
                ForEach([150, 250, 500], id: \.self) { ml in
                    Button("+ \(ml) ml") {
                        withAnimation { try? store.addWater(ml: ml) }
                    }
                    .buttonStyle(SecondaryButtonStyle())
                    .accessibilityLabel("\(ml) milliliter water toevoegen")
                }
            }
        }
        .card()
    }
}

struct DayOverviewCard: View {
    @Environment(AppStore.self) private var store
    let dayKey: String
    let phase: Int
    let movementTarget: Int

    var body: some View {
        let meals = store.meals(dayKey: dayKey)
        let focus = HabitService.focusHabit(phase: phase, dayKey: dayKey)
        VStack(alignment: .leading, spacing: 10) {
            SectionTitle(title: "Jouw dag in het kort", systemImage: "sun.horizon")
            ForEach(meals) { meal in
                NavigationLink { MealDetailView(meal: meal) } label: {
                    HStack {
                        Image(systemName: meal.slot.systemImage).frame(width: 24).foregroundStyle(Theme.primary)
                        VStack(alignment: .leading) {
                            Text(meal.slot.label).font(.caption).foregroundStyle(Theme.secondaryText)
                            Text(meal.recipe?.name ?? "Onbekend recept").font(.subheadline).foregroundStyle(Theme.text)
                        }
                        Spacer()
                        if meal.completed { Image(systemName: "checkmark.circle.fill").foregroundStyle(Theme.primary) }
                    }
                }
                .buttonStyle(.plain)
            }
            Divider()
            Label("\(movementTarget) minuten bewegen", systemImage: "figure.walk").font(.subheadline)
            Label("Extra aandacht: \(focus.title.lowercased())", systemImage: focus.systemImage).font(.subheadline)
            Label("Fase \(phase): \(PhaseService.phase(phase).name)", systemImage: "leaf").font(.subheadline).foregroundStyle(Theme.secondaryText)
        }
        .card()
    }
}

struct FactCard: View {
    let fact: HealthFact
    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("Weetje van vandaag", systemImage: "lightbulb").font(.caption.weight(.semibold)).foregroundStyle(Theme.accent)
            Text(fact.title).font(.headline).foregroundStyle(Theme.text)
            Text(fact.tip).font(.subheadline).foregroundStyle(Theme.secondaryText).lineLimit(2)
        }
        .card()
    }
}

struct TimelineRow: View {
    let activity: DayActivity
    let isCurrent: Bool
    let now: Date
    let onToggle: () -> Void
    let onOpen: () -> Void

    var body: some View {
        HStack(alignment: .center, spacing: 12) {
            Text(DutchFormat.time(activity.scheduledAt))
                .font(.subheadline.monospacedDigit())
                .foregroundStyle(isCurrent ? Theme.primary : Theme.secondaryText)
                .frame(width: 50, alignment: .leading)
            Image(systemName: activity.category.systemImage)
                .foregroundStyle(activity.category == .water ? Theme.water : Theme.sage)
                .frame(width: 22)
            VStack(alignment: .leading, spacing: 2) {
                Text(activity.title)
                    .font(.subheadline.weight(isCurrent ? .bold : .regular))
                    .foregroundStyle(activity.status == .afgerond || activity.status == .overgeslagen ? Theme.secondaryText : Theme.text)
                    .strikethrough(activity.status == .overgeslagen)
                if activity.status == .uitgesteld || activity.status == .overgeslagen {
                    Text(activity.status.label).font(.caption2).foregroundStyle(Theme.accent)
                }
            }
            Spacer()
            Button(action: onToggle) {
                Image(systemName: activity.status == .afgerond ? "checkmark.circle.fill" : "circle")
                    .font(.title2)
                    .foregroundStyle(activity.status == .afgerond ? Theme.primary : Theme.secondaryText.opacity(0.6))
                    .frame(minWidth: 44, minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(activity.status == .afgerond ? "Afvinken ongedaan maken" : "Afvinken")
        }
        .padding(.vertical, 2)
        .padding(.horizontal, 4)
        .background(isCurrent ? Theme.primary.opacity(0.08) : .clear, in: RoundedRectangle(cornerRadius: 12))
        .contentShape(Rectangle())
        .onTapGesture(perform: onOpen)
        .accessibilityAction(named: "Details openen", onOpen)
    }
}
