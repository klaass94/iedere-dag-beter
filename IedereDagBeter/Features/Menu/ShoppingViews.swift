import SwiftUI

struct ShoppingListView: View {
    @Environment(AppStore.self) private var store
    @State private var weekKey: String?
    @State private var showAdd = false
    @State private var newName = ""
    @State private var newAmount = ""
    @State private var newCategory: ShoppingCategory = .overig

    var body: some View {
        let _ = store.revision
        let nextApproved = store.menu(weekKey: store.nextWeekKey)?.approved == true
        let selectedWeek = weekKey ?? (nextApproved && Calendar.app.component(.weekday, from: store.now) == (store.profile?.prepWeekday ?? 1)
            ? store.nextWeekKey : store.currentWeekKey)
        let menuApproved = store.menu(weekKey: selectedWeek)?.approved == true
        let items = store.shoppingItems(weekKey: selectedWeek)
        let open = items.filter { !$0.checked }.count

        List {
            if nextApproved {
                Picker("Week", selection: Binding(get: { selectedWeek }, set: { weekKey = $0 })) {
                    Text("Deze week").tag(store.currentWeekKey)
                    Text("Volgende week").tag(store.nextWeekKey)
                }
                .pickerStyle(.segmented)
                .listRowBackground(Color.clear)
            }

            if !menuApproved {
                Section {
                    Text("Keur eerst het weekmenu goed; daarna maakt de app automatisch je boodschappenlijst.")
                        .foregroundStyle(Theme.secondaryText)
                    NavigationLink("Naar het weekmenu") { WeekMenuView(weekKey: selectedWeek) }
                }
            } else if items.isEmpty {
                Section { Text("Je hebt alles al in huis, of er staan nog geen maaltijden gepland.").foregroundStyle(Theme.secondaryText) }
            } else {
                Section {
                    Text(open == 0 ? "Alles afgevinkt. Klaar!" : "Nog \(open) van \(items.count) producten.")
                        .font(.subheadline).foregroundStyle(Theme.secondaryText)
                }
            }

            ForEach(ShoppingCategory.allCases) { category in
                let inCategory = items.filter { $0.category == category }.sorted { ($0.checked ? 1 : 0, $0.name) < ($1.checked ? 1 : 0, $1.name) }
                if !inCategory.isEmpty {
                    Section {
                        ForEach(inCategory) { item in
                            ShoppingRow(item: item) { withAnimation { store.toggle(item) } }
                                .swipeActions {
                                    Button(role: .destructive) { store.delete(item) } label: { Label("Verwijder", systemImage: "trash") }
                                }
                        }
                    } header: {
                        Label(category.label, systemImage: category.systemImage)
                    }
                }
            }

            Section {
                Text("Hoeveelheden zijn opgeteld voor \(store.profile?.persons ?? 1) \(store.profile?.persons == 1 ? "persoon" : "personen") en afgerond op hele stuks of verpakkingen waar dat logisch is. Productnamen zijn gangbare namen; de app gebruikt geen actuele prijzen of voorraad van Albert Heijn.")
                    .font(.footnote).foregroundStyle(Theme.secondaryText)
            }
        }
        .navigationTitle("Boodschappen")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                ShareLink(item: ShoppingListService.shareText(items: items.map { ($0.name, $0.amountText, $0.category, $0.checked) })) {
                    Image(systemName: "square.and.arrow.up")
                }
                .accessibilityLabel("Deel boodschappenlijst")
            }
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAdd = true } label: { Image(systemName: "plus") }
                    .accessibilityLabel("Product toevoegen")
            }
        }
        .sheet(isPresented: $showAdd) {
            NavigationStack {
                Form {
                    TextField("Product", text: $newName)
                    TextField("Hoeveelheid (optioneel)", text: $newAmount)
                    Picker("Categorie", selection: $newCategory) {
                        ForEach(ShoppingCategory.allCases) { Text($0.label).tag($0) }
                    }
                }
                .navigationTitle("Product toevoegen")
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) { Button("Annuleer") { showAdd = false } }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Toevoegen") {
                            store.addManualItem(name: newName, amount: newAmount, category: newCategory, weekKey: selectedWeek)
                            newName = ""
                            newAmount = ""
                            showAdd = false
                        }
                        .disabled(newName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                }
            }
            .presentationDetents([.medium])
        }
    }
}

struct ShoppingRow: View {
    let item: ShoppingItem
    let onToggle: () -> Void

    var body: some View {
        Button(action: onToggle) {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: item.checked ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(item.checked ? Theme.primary : Theme.secondaryText)
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name)
                        .strikethrough(item.checked)
                        .foregroundStyle(item.checked ? Theme.secondaryText : Theme.text)
                    if !item.amountText.isEmpty {
                        Text(item.amountText).font(.caption).foregroundStyle(Theme.secondaryText)
                    }
                    if !item.note.isEmpty {
                        Text(item.note).font(.caption2).foregroundStyle(Theme.accent)
                    }
                }
                Spacer()
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(item.checked ? .isSelected : [])
    }
}

struct PantryView: View {
    @Environment(AppStore.self) private var store
    @State private var showAdd = false

    var body: some View {
        let _ = store.revision
        let items = store.pantryItems()
        List {
            Section {
                Text("Registreer wat je al in huis hebt. Met een hoeveelheid trekt de app die af van je boodschappenlijst. Zonder hoeveelheid krijg je alleen een herinnering om je voorraad te controleren.")
                    .font(.footnote).foregroundStyle(Theme.secondaryText)
            }
            if items.isEmpty {
                Section { Text("Nog niets geregistreerd.").foregroundStyle(Theme.secondaryText) }
            }
            ForEach(items) { item in
                PantryRow(item: item)
                    .swipeActions {
                        Button(role: .destructive) { store.removePantry(item) } label: { Label("Verwijder", systemImage: "trash") }
                    }
            }
        }
        .navigationTitle("Wat heb ik in huis?")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button { showAdd = true } label: { Image(systemName: "plus") }.accessibilityLabel("Voorraad toevoegen")
            }
        }
        .sheet(isPresented: $showAdd) { PantryAddSheet() }
    }
}

struct PantryRow: View {
    @Environment(AppStore.self) private var store
    let item: PantryItem

    var body: some View {
        let unit = IngredientDatabase.ingredient(id: item.ingredientID)?.unit ?? "g"
        HStack {
            Text(item.name)
            Spacer()
            Menu {
                Button("Hoeveelheid onbekend") { store.setPantry(ingredientID: item.ingredientID, grams: nil) }
                ForEach([100, 250, 500, 1000], id: \.self) { amount in
                    Button("\(amount) \(unit)") { store.setPantry(ingredientID: item.ingredientID, grams: Double(amount)) }
                }
                Button("Op") { store.removePantry(item) }
            } label: {
                Text(item.grams.map { "\(Int($0)) \(unit)" } ?? "onbekend").foregroundStyle(Theme.primary)
            }
        }
    }
}

struct PantryAddSheet: View {
    @Environment(AppStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @State private var search = ""
    @State private var selected: Ingredient?
    @State private var knowsAmount = true
    @State private var amount: Double = 250

    var body: some View {
        NavigationStack {
            Form {
                if let selected {
                    Section(selected.name) {
                        Toggle("Ik weet de hoeveelheid", isOn: $knowsAmount)
                        if knowsAmount {
                            Stepper("\(Int(amount)) \(selected.unit)", value: $amount, in: 10...5000, step: amount < 100 ? 10 : 50)
                        }
                        Button("Opslaan") {
                            store.setPantry(ingredientID: selected.id, grams: knowsAmount ? amount : nil)
                            dismiss()
                        }
                    }
                    Button("Ander product kiezen") { self.selected = nil }
                } else {
                    Section {
                        ForEach(IngredientDatabase.all.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }.sorted { $0.name < $1.name }) { ingredient in
                            Button(ingredient.name) { selected = ingredient }
                                .foregroundStyle(Theme.text)
                        }
                    }
                }
            }
            .searchable(text: $search, prompt: "Zoek een product")
            .navigationTitle("Voorraad toevoegen")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Annuleer") { dismiss() } } }
        }
    }
}
