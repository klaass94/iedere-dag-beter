import Charts
import SwiftUI

struct WaterView: View {
    @Environment(AppStore.self) private var store
    @State private var customAmount: Double = 200
    @State private var isWater = true
    @State private var showCustom = false

    var body: some View {
        let _ = store.revision
        let dayKey = store.todayKey
        let total = store.waterTotal(dayKey: dayKey)
        let onlyWater = store.waterTotal(dayKey: dayKey, onlyWater: true)
        let target = store.profile?.waterTargetMl ?? 1500
        let entries = store.waterEntries(dayKey: dayKey)

        ScrollView {
            VStack(spacing: 16) {
                ZStack {
                    ProgressRing(progress: Double(total) / Double(max(target, 1)), color: Theme.water, lineWidth: 18)
                    VStack(spacing: 4) {
                        Image(systemName: "drop.fill").font(.title).foregroundStyle(Theme.water)
                        Text(DutchFormat.liters(total)).font(.largeTitle.bold())
                        Text("van \(DutchFormat.liters(target))").foregroundStyle(Theme.secondaryText)
                    }
                }
                .frame(width: 220, height: 220)
                .padding(.top)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Vandaag \(total) milliliter van \(target) milliliter gedronken")

                if total >= target {
                    Label("Drinkdoel gehaald. Goed gedaan!", systemImage: "checkmark.seal.fill").foregroundStyle(Theme.primary)
                }

                VStack(spacing: 12) {
                    HStack(spacing: 8) {
                        ForEach([150, 250, 500], id: \.self) { ml in
                            Button("+ \(ml) ml") { try? store.addWater(ml: ml) }
                                .buttonStyle(PrimaryButtonStyle(color: Theme.water))
                        }
                    }
                    Button("Andere hoeveelheid") { showCustom = true }
                        .buttonStyle(SecondaryButtonStyle())
                    Text("Water: \(DutchFormat.liters(onlyWater)) · Overig vocht (thee, koffie zonder suiker): \(DutchFormat.liters(total - onlyWater))")
                        .font(.footnote)
                        .foregroundStyle(Theme.secondaryText)
                        .multilineTextAlignment(.center)
                }
                .card()

                WaterWeekChart()

                VStack(alignment: .leading, spacing: 8) {
                    SectionTitle(title: "Vandaag geregistreerd", systemImage: "list.bullet")
                    if entries.isEmpty {
                        Text("Nog niets geregistreerd.").foregroundStyle(Theme.secondaryText)
                    }
                    ForEach(entries) { entry in
                        HStack {
                            Text(DutchFormat.time(entry.date)).monospacedDigit().foregroundStyle(Theme.secondaryText)
                            Text("\(entry.ml) ml \(entry.isWater ? "water" : "overig vocht")")
                            Spacer()
                            Button(role: .destructive) { store.deleteWater(entry) } label: {
                                Image(systemName: "trash")
                            }
                            .accessibilityLabel("Verwijder \(entry.ml) milliliter")
                        }
                    }
                }
                .card()

                Text("Je drinkdoel is persoonlijk afgestemd op je activiteit. Water, thee en koffie zonder suiker tellen mee. Je kunt het doel aanpassen bij Meer › Doelen en plan.")
                    .font(.footnote).foregroundStyle(Theme.secondaryText)
            }
            .padding()
        }
        .screenBackground()
        .navigationTitle("Water")
        .sheet(isPresented: $showCustom) {
            NavigationStack {
                Form {
                    Stepper("\(Int(customAmount)) ml", value: $customAmount, in: 50...1000, step: 50)
                    Toggle("Dit was water", isOn: $isWater)
                    Text("Zet uit voor thee, koffie of ander vocht zonder suiker.").font(.footnote).foregroundStyle(Theme.secondaryText)
                }
                .navigationTitle("Hoeveelheid")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Annuleer") { showCustom = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Toevoegen") {
                            do { try store.addWater(ml: Int(customAmount), isWater: isWater) } catch { store.errorMessage = error.localizedDescription }
                            showCustom = false
                        }
                    }
                }
            }
            .presentationDetents([.medium])
        }
    }
}

struct DailyValue: Identifiable {
    let date: Date
    let value: Double
    var id: Date { date }
}

struct WaterWeekChart: View {
    @Environment(AppStore.self) private var store

    var body: some View {
        let target = Double(store.profile?.waterTargetMl ?? 1500)
        let data = (0..<7).reversed().map { offset -> DailyValue in
            let date = Calendar.app.addingDays(-offset, to: store.now)
            return DailyValue(date: date, value: Double(store.waterTotal(dayKey: DayKey.key(for: date))))
        }
        VStack(alignment: .leading, spacing: 8) {
            SectionTitle(title: "Afgelopen 7 dagen", systemImage: "chart.bar")
            Chart {
                ForEach(data) { item in
                    BarMark(x: .value("Dag", item.date, unit: .day), y: .value("Milliliter", item.value))
                        .foregroundStyle(item.value >= target ? Theme.water : Theme.water.opacity(0.45))
                        .cornerRadius(6)
                }
                RuleMark(y: .value("Doel", target))
                    .foregroundStyle(Theme.accent)
                    .lineStyle(StrokeStyle(lineWidth: 1, dash: [4]))
            }
            .chartXAxis {
                AxisMarks(values: .stride(by: .day)) { _ in AxisValueLabel(format: .dateTime.weekday(.abbreviated)) }
            }
            .frame(height: 160)
            Text("Doel gehaald op \(data.filter { $0.value >= target }.count) van de 7 dagen.")
                .font(.footnote).foregroundStyle(Theme.secondaryText)
        }
        .card()
    }
}
