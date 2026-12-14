import SwiftUI

struct OnboardingView: View {
    @Environment(AppStore.self) private var store
    @State private var draft = UserProfile()
    @State private var step = 0
    @State private var errors: [String] = []

    private let titles = ["Welkom", "Over jou", "Je dagritme", "Bewegen", "Eten", "Gezondheid", "Je doel", "Jouw voorstel"]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if step > 0 {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Stap \(step) van \(titles.count - 1) · \(titles[step])")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Theme.secondaryText)
                        ProgressView(value: Double(step), total: Double(titles.count - 1))
                            .tint(Theme.primary)
                    }
                    .padding(.horizontal)
                    .padding(.top, 8)
                    .accessibilityElement(children: .combine)
                }

                content
                    .animation(.easeInOut, value: step)

                if !errors.isEmpty {
                    VStack(alignment: .leading, spacing: 4) {
                        ForEach(errors, id: \.self) { Text("• \($0)") }
                    }
                    .font(.footnote)
                    .foregroundStyle(Theme.accent)
                    .padding(.horizontal)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }

                if step < titles.count - 1 {
                    HStack(spacing: 12) {
                        if step > 0 {
                            Button("Terug") { errors = []; step -= 1 }
                                .buttonStyle(SecondaryButtonStyle())
                                .frame(maxWidth: 120)
                        }
                        Button(step == 0 ? "Laten we beginnen" : "Volgende") { next() }
                            .buttonStyle(PrimaryButtonStyle())
                    }
                    .padding()
                }
            }
            .screenBackground()
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    @ViewBuilder private var content: some View {
        switch step {
        case 0: WelcomeStep()
        case 1: Form { PersonalFormSection(profile: draft) }.scrollContentBackground(.hidden)
        case 2: Form { RhythmFormSection(profile: draft) }.scrollContentBackground(.hidden)
        case 3: Form { ActivityFormSection(profile: draft) }.scrollContentBackground(.hidden)
        case 4: Form { FoodFormSection(profile: draft) }.scrollContentBackground(.hidden)
        case 5: Form { HealthFormSection(profile: draft) }.scrollContentBackground(.hidden)
        case 6: Form { GoalFormSection(profile: draft) }.scrollContentBackground(.hidden)
        default:
            ProposalView(profile: draft, onBack: { step -= 1 }) { plan in
                store.completeOnboarding(profile: draft, plan: plan)
            }
        }
    }

    private func next() {
        errors = validate(step: step)
        guard errors.isEmpty else { return }
        step += 1
    }

    private func validate(step: Int) -> [String] {
        switch step {
        case 1:
            var result = EnergyService.validate(PlanInput(profile: draft)).filter { !$0.contains("streefgewicht") }
            if draft.firstName.trimmingCharacters(in: .whitespaces).isEmpty { result.insert("Vul je voornaam in.", at: 0) }
            return result
        case 2:
            var result: [String] = []
            if draft.hasWork && draft.workdays.isEmpty { result.append("Kies minimaal één werkdag of zet 'Ik werk' uit.") }
            if draft.hasWork && draft.workEndMinutes <= draft.workStartMinutes { result.append("De eindtijd van je werk moet na de begintijd liggen.") }
            let sleep = (draft.bedMinutes - draft.wakeMinutes + 1440) % 1440
            if sleep < 12 * 60 { result.append("Tussen opstaan en naar bed zit minder dan 12 uur. Controleer je tijden.") }
            return result
        case 6:
            return EnergyService.validate(PlanInput(profile: draft))
        default:
            return []
        }
    }
}

private struct WelcomeStep: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                Image(systemName: "leaf.circle.fill")
                    .font(.system(size: 64))
                    .foregroundStyle(Theme.primary)
                    .accessibilityHidden(true)
                Text("iedere dag beter")
                    .font(.largeTitle.bold())
                Text("Je hoeft niet alles tegelijk te veranderen.\nIedere dag een beetje beter.")
                    .font(.title3)
                    .foregroundStyle(Theme.text)
                VStack(alignment: .leading, spacing: 14) {
                    feature("calendar", "Elke ochtend een duidelijk dagschema")
                    feature("fork.knife", "Automatisch een gezond weekmenu en boodschappenlijst")
                    feature("drop", "Drinken, bewegen en slapen op vaste momenten")
                    feature("lock.shield", "Alles blijft op je eigen iPhone. Geen account, geen internet nodig")
                }
                .card()
                Text("De intake duurt ongeveer vijf minuten. Je kunt alles later aanpassen.")
                    .font(.footnote)
                    .foregroundStyle(Theme.secondaryText)
            }
            .padding()
        }
    }

    private func feature(_ icon: String, _ text: String) -> some View {
        HStack(spacing: 12) {
            Image(systemName: icon).foregroundStyle(Theme.primary).frame(width: 28)
            Text(text)
        }
    }
}

struct ProposalView: View {
    let profile: UserProfile
    var onBack: () -> Void
    var onAccept: (LifestylePlan) -> Void
    @State private var showCalculation = false

    var body: some View {
        let plan = EnergyService.makePlan(for: PlanInput(profile: profile))
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Jouw persoonlijke voorstel, \(profile.firstName)")
                    .font(.title2.bold())

                if plan.mode == .referral {
                    VStack(alignment: .leading, spacing: 8) {
                        Label("Overleg met je huisarts of diëtist", systemImage: "stethoscope")
                            .font(.headline).foregroundStyle(Theme.accent)
                        ForEach(plan.referralReasons, id: \.self) { Text("• \($0)").font(.subheadline) }
                    }
                    .card()
                }

                VStack(alignment: .leading, spacing: 12) {
                    SectionTitle(title: "Je dagelijkse richtlijn", systemImage: "target")
                    row("Energie", "ongeveer \(plan.calorieTarget) kcal")
                    row("Eiwit", "ongeveer \(plan.proteinGrams) g")
                    row("Vezels", "30–40 g")
                    row("Groente en fruit", "250 g groente, 2 porties fruit")
                    row("Drinken", DutchFormat.liters(plan.waterTargetMl))
                    if plan.mode == .gradualLoss {
                        row("Verwacht tempo", "± \(DutchFormat.decimal(plan.expectedKgPerWeek, digits: 2)) kg per week")
                        if let date = plan.realisticTargetDate {
                            row("Streefgewicht haalbaar rond", DutchFormat.date(date))
                        }
                    }
                    Text("Je ziet calorieën niet steeds op je dashboard. De app vertaalt dit naar een weekmenu met passende porties.")
                        .font(.footnote).foregroundStyle(Theme.secondaryText)
                }
                .card()

                if let warning = plan.targetDateWarning {
                    Label(warning, systemImage: "calendar.badge.exclamationmark")
                        .font(.subheadline)
                        .card()
                }
                ForEach(plan.messages, id: \.self) { message in
                    Label(message, systemImage: "info.circle").font(.subheadline).card()
                }

                VStack(alignment: .leading, spacing: 10) {
                    SectionTitle(title: "Zo ziet je week eruit", systemImage: "calendar")
                    Text("• Elke dag een planning met maaltijden, drinkmomenten en beweging.")
                    Text("• Dagelijks \(MovementPlanner.dailyMinutes(level: profile.activityLevel, goal: profile.movementGoalMinutes, phase: 1, programDays: 0)) minuten bewegen om mee te beginnen, daarna geleidelijk meer.")
                    Text("• Op \(DutchFormat.weekdayName(profile.weighWeekday)) een weegmoment; op zondag je weekvoorbereiding.")
                    Text("• Je start in fase 1: Fundament. Je eerste weekmenu en boodschappenlijst worden direct klaargezet.")
                }
                .font(.subheadline)
                .card()

                DisclosureGroup("Hoe is dit berekend?", isExpanded: $showCalculation) {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(plan.calculationSteps, id: \.self) { Text($0) }
                        Text("Dit is een schatting, geen medisch advies.").italic()
                    }
                    .font(.footnote)
                    .padding(.top, 8)
                }
                .card()

                Button("Voorstel accepteren en beginnen") { onAccept(plan) }
                    .buttonStyle(PrimaryButtonStyle())
                Button("Gegevens aanpassen") { onBack() }
                    .buttonStyle(SecondaryButtonStyle())
            }
            .padding()
        }
    }

    private func row(_ title: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).foregroundStyle(Theme.secondaryText)
            Spacer()
            Text(value).fontWeight(.semibold).multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
    }
}
