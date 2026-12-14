import SwiftUI

/// Herbruikbare formulieronderdelen voor de intake én de instellingen.

struct ExplanationText: View {
    let text: String
    var body: some View {
        Text(text).font(.footnote).foregroundStyle(Theme.secondaryText)
    }
}

struct NumberField: View {
    let title: String
    @Binding var value: Double
    let unit: String

    var body: some View {
        HStack {
            Text(title)
            Spacer()
            TextField(title, value: $value, format: .number.precision(.fractionLength(0...1)))
                .keyboardType(.decimalPad)
                .multilineTextAlignment(.trailing)
                .frame(maxWidth: 90)
            Text(unit).foregroundStyle(Theme.secondaryText)
        }
    }
}

struct PersonalFormSection: View {
    @Bindable var profile: UserProfile

    var body: some View {
        Section {
            TextField("Voornaam", text: $profile.firstName)
                .textContentType(.givenName)
            DatePicker("Geboortedatum", selection: $profile.birthDate, in: ...Date(), displayedComponents: .date)
            NumberField(title: "Lengte", value: $profile.heightCm, unit: "cm")
            NumberField(title: "Huidig gewicht", value: $profile.startWeightKg, unit: "kg")
            NumberField(title: "Gewenst gewicht", value: $profile.targetWeightKg, unit: "kg")
            Picker("Geslacht", selection: $profile.sex) {
                ForEach(Sex.allCases) { Text($0.label).tag($0) }
            }
        } footer: {
            ExplanationText(text: "Leeftijd, lengte, gewicht en geslacht zijn nodig om je energiebehoefte te schatten met de Mifflin-St Jeor-formule. Je voornaam gebruikt de app om je persoonlijk aan te spreken. Alles blijft op je iPhone.")
        }
    }
}

struct RhythmFormSection: View {
    @Bindable var profile: UserProfile
    private let weekdayOrder = [2, 3, 4, 5, 6, 7, 1]

    var body: some View {
        Section("Werkdagen") {
            Toggle("Ik werk (of heb vaste dagbesteding)", isOn: $profile.hasWork)
            if profile.hasWork {
                ForEach(weekdayOrder, id: \.self) { day in
                    Toggle(DutchFormat.weekdayName(day).capitalized, isOn: Binding(
                        get: { profile.workdays.contains(day) },
                        set: { on in
                            if on { if !profile.workdays.contains(day) { profile.workdays.append(day) } }
                            else { profile.workdays.removeAll { $0 == day } }
                        }
                    ))
                }
                MinutesPicker(title: "Begintijd werk", minutes: $profile.workStartMinutes)
                MinutesPicker(title: "Eindtijd werk", minutes: $profile.workEndMinutes)
                MinutesPicker(title: "Lunchpauze om", minutes: $profile.lunchStartMinutes)
                Stepper("Lunchpauze: \(profile.lunchDurationMinutes) min", value: $profile.lunchDurationMinutes, in: 15...90, step: 5)
                Picker("Soort werk", selection: $profile.workType) {
                    ForEach(WorkType.allCases) { Text($0.label).tag($0) }
                }
            }
        }
        Section {
            MinutesPicker(title: "Opstaan", minutes: $profile.wakeMinutes)
            MinutesPicker(title: "Naar bed", minutes: $profile.bedMinutes)
        } header: {
            Text(profile.hasWork ? "Op werkdagen" : "Doordeweeks")
        }
        Section {
            MinutesPicker(title: "Opstaan", minutes: $profile.weekendWakeMinutes)
            MinutesPicker(title: "Naar bed", minutes: $profile.weekendBedMinutes)
        } header: {
            Text(profile.hasWork ? "Op vrije dagen en in het weekend" : "In het weekend")
        } footer: {
            ExplanationText(text: "Met je ritme plant de app je maaltijden, drinkmomenten en beweging op logische momenten.")
        }
    }
}

struct ActivityFormSection: View {
    @Bindable var profile: UserProfile

    var body: some View {
        Section {
            Picker("Hoeveel beweeg je nu?", selection: $profile.activityLevel) {
                ForEach(ActivityLevel.allCases) { level in
                    Text(level.label).tag(level)
                }
            }
            .pickerStyle(.inline)
            .labelsHidden()
            ExplanationText(text: profile.activityLevel.explanation)
        } header: {
            Text("Huidig niveau")
        }
        Section {
            Toggle("Ik wandel regelmatig", isOn: $profile.walksRegularly)
            Toggle("Ik fiets regelmatig", isOn: $profile.cycles)
            Toggle("Ik sport", isOn: $profile.sports)
            Stepper("Beweegdoel: \(profile.movementGoalMinutes) min per dag", value: $profile.movementGoalMinutes, in: 10...120, step: 5)
        } footer: {
            ExplanationText(text: "De app begint op je huidige niveau en bouwt geleidelijk op naar je doel. De Beweegrichtlijnen adviseren minstens 150 minuten per week.")
        }
    }
}

struct FoodFormSection: View {
    @Bindable var profile: UserProfile

    var body: some View {
        Section {
            TextField("Wat eet je graag? (optioneel)", text: $profile.likedFoods, axis: .vertical)
            NavigationLink {
                IngredientDislikePicker(profile: profile)
            } label: {
                LabeledContent("Dit lust ik niet", value: profile.dislikedIngredientIDs.isEmpty ? "Niets" : "\(profile.dislikedIngredientIDs.count) producten")
            }
        } header: {
            Text("Smaak")
        }
        Section {
            ForEach(Allergen.allCases) { allergen in
                Toggle(allergen.label, isOn: Binding(
                    get: { profile.allergens.contains(allergen) },
                    set: { on in
                        var set = profile.allergens
                        if on { set.insert(allergen) } else { set.remove(allergen) }
                        profile.allergens = set
                    }
                ))
            }
        } header: {
            Text("Allergieën en intoleranties")
        } footer: {
            ExplanationText(text: "Recepten met deze allergenen worden nooit voorgesteld. Controleer bij een ernstige allergie altijd zelf het etiket.")
        }
        Section("Dieetwensen") {
            ForEach(DietPreference.allCases) { diet in
                Toggle(diet.label, isOn: Binding(
                    get: { profile.diets.contains(diet) },
                    set: { on in
                        var set = profile.diets
                        if on { set.insert(diet) } else { set.remove(diet) }
                        profile.diets = set
                    }
                ))
            }
        }
        Section {
            Stepper("Kooktijd doordeweeks: max. \(profile.maxCookMinutes) min", value: $profile.maxCookMinutes, in: 10...90, step: 5)
            Stepper("Ik kook voor \(profile.persons) \(profile.persons == 1 ? "persoon" : "personen")", value: $profile.persons, in: 1...8)
            HStack {
                Text("Boodschappenbudget per week")
                Spacer()
                TextField("optioneel", value: $profile.weeklyBudget, format: .currency(code: "EUR"))
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .frame(maxWidth: 110)
            }
        } header: {
            Text("Koken")
        } footer: {
            ExplanationText(text: "In het weekend mag een recept wat langer duren. De app gebruikt geen actuele supermarktprijzen; je budget is een geheugensteun.")
        }
    }
}

struct IngredientDislikePicker: View {
    @Bindable var profile: UserProfile
    @State private var search = ""

    var body: some View {
        List {
            ForEach(IngredientDatabase.selectableForDislikes.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }) { ingredient in
                Button {
                    if let index = profile.dislikedIngredientIDs.firstIndex(of: ingredient.id) {
                        profile.dislikedIngredientIDs.remove(at: index)
                    } else {
                        profile.dislikedIngredientIDs.append(ingredient.id)
                    }
                } label: {
                    HStack {
                        Text(ingredient.name).foregroundStyle(Theme.text)
                        Spacer()
                        if profile.dislikedIngredientIDs.contains(ingredient.id) {
                            Image(systemName: "hand.thumbsdown.fill").foregroundStyle(Theme.accent)
                        }
                    }
                }
                .accessibilityAddTraits(profile.dislikedIngredientIDs.contains(ingredient.id) ? .isSelected : [])
            }
        }
        .searchable(text: $search, prompt: "Zoek een product")
        .navigationTitle("Dit lust ik niet")
    }
}

struct HealthFormSection: View {
    @Bindable var profile: UserProfile

    var body: some View {
        Section {
            Toggle("Ik heb een medische aandoening die mijn voeding beïnvloedt (bijv. diabetes, nier- of darmziekte)", isOn: $profile.hasNutritionCondition)
            Toggle("Ik gebruik medicatie die relevant is voor gewicht of bloedsuiker", isOn: $profile.usesRelevantMedication)
            Toggle("Ik heb beperkingen bij het bewegen", isOn: $profile.hasMovementLimitation)
            Toggle("Ik ben zwanger of geef borstvoeding", isOn: $profile.isPregnantOrBreastfeeding)
            Toggle("Ik heb (eerder) te maken gehad met een eetprobleem", isOn: $profile.hasEatingDisorderHistory)
            Toggle("Ik heb een vochtbeperking van mijn arts", isOn: $profile.hasFluidRestriction)
            TextField("Overige opmerkingen (optioneel)", text: $profile.healthNotes, axis: .vertical)
        } footer: {
            ExplanationText(text: "Deze vragen zijn er voor je veiligheid. Als afvallen in jouw situatie extra begeleiding vraagt, schrijft de app geen calorietekort voor en adviseert hij overleg met je huisarts of een diëtist. De app stelt geen diagnoses.")
        }
    }
}

struct GoalFormSection: View {
    @Bindable var profile: UserProfile

    var body: some View {
        Section {
            NumberField(title: "Streefgewicht", value: $profile.targetWeightKg, unit: "kg")
            Toggle("Streefdatum instellen", isOn: Binding(
                get: { profile.targetDate != nil },
                set: { profile.targetDate = $0 ? Calendar.app.date(byAdding: .month, value: 6, to: Date()) : nil }
            ))
            if profile.targetDate != nil {
                DatePicker("Streefdatum", selection: Binding(
                    get: { profile.targetDate ?? Date() },
                    set: { profile.targetDate = $0 }
                ), in: Date()..., displayedComponents: .date)
            }
            Picker("Weegmoment", selection: $profile.weighWeekday) {
                ForEach([2, 3, 4, 5, 6, 7, 1], id: \.self) { Text(DutchFormat.weekdayName($0).capitalized).tag($0) }
            }
        } header: {
            Text("Verantwoord afvallen en gezonder leven")
        } footer: {
            ExplanationText(text: "Een streefdatum is optioneel. De app waarschuwt als die onrealistisch snel is. Je weegt één keer per week, op een vaste dag.")
        }
    }
}
