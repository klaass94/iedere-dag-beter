import Foundation

/// Invoer voor de afvalplanberekening, los van SwiftData zodat het goed testbaar is.
struct PlanInput: Equatable {
    var age: Int
    var sex: Sex
    var heightCm: Double
    var weightKg: Double
    var targetWeightKg: Double
    var activityLevel: ActivityLevel
    var workType: WorkType
    var targetDate: Date?
    var hasNutritionCondition: Bool = false
    var usesRelevantMedication: Bool = false
    var isPregnantOrBreastfeeding: Bool = false
    var hasEatingDisorderHistory: Bool = false
    var hasFluidRestriction: Bool = false
    var hasMovementLimitation: Bool = false

    init(age: Int, sex: Sex, heightCm: Double, weightKg: Double, targetWeightKg: Double,
         activityLevel: ActivityLevel, workType: WorkType, targetDate: Date? = nil) {
        self.age = age
        self.sex = sex
        self.heightCm = heightCm
        self.weightKg = weightKg
        self.targetWeightKg = targetWeightKg
        self.activityLevel = activityLevel
        self.workType = workType
        self.targetDate = targetDate
    }

    init(profile: UserProfile, currentWeight: Double? = nil) {
        self.init(age: profile.age(), sex: profile.sex, heightCm: profile.heightCm,
                  weightKg: currentWeight ?? profile.startWeightKg, targetWeightKg: profile.targetWeightKg,
                  activityLevel: profile.activityLevel, workType: profile.workType, targetDate: profile.targetDate)
        hasNutritionCondition = profile.hasNutritionCondition
        usesRelevantMedication = profile.usesRelevantMedication
        isPregnantOrBreastfeeding = profile.isPregnantOrBreastfeeding
        hasEatingDisorderHistory = profile.hasEatingDisorderHistory
        hasFluidRestriction = profile.hasFluidRestriction
        hasMovementLimitation = profile.hasMovementLimitation
    }
}

enum PlanMode: Equatable {
    /// Verantwoord, voorzichtig energietekort.
    case gradualLoss
    /// Gezond eten op onderhoudsniveau (geen afvaldoel of al op streefgewicht).
    case maintenance
    /// Geen automatisch tekort: verwijzing naar arts of diëtist.
    case referral
}

struct LifestylePlan: Equatable {
    var mode: PlanMode
    var bmr: Int
    var tdee: Int
    var calorieTarget: Int
    var deficit: Int
    var proteinGrams: Int
    var fiberGrams: Int
    var vegetableGrams: Int = 250
    var fruitPortions: Int = 2
    var waterTargetMl: Int
    var bmi: Double
    var expectedKgPerWeek: Double
    var realisticTargetDate: Date?
    var targetDateWarning: String?
    var messages: [String]
    var referralReasons: [String]
    /// Uitleg van de berekening, stap voor stap, om inzichtelijk te maken hoe het plan tot stand kwam.
    var calculationSteps: [String]
}

/// Regelgebaseerde (geen AI) berekening van energiebehoefte en een verantwoord plan.
enum EnergyService {
    static let maxDeficit = 500
    static let maxDeficitFraction = 0.20
    static let minimumIntakeWomen = 1200
    static let minimumIntakeMen = 1500
    static let minimumIntakeOther = 1350
    static let maxSafeKgPerWeek = 0.5
    static let plannedKgPerWeek = 0.4

    /// Mifflin-St Jeor (1990): 10 × gewicht + 6,25 × lengte − 5 × leeftijd + s
    /// met s = +5 (man), −161 (vrouw). Voor "anders" gebruiken we het gemiddelde (−78).
    static func bmr(weightKg: Double, heightCm: Double, age: Int, sex: Sex) -> Double {
        let base = 10 * weightKg + 6.25 * heightCm - 5 * Double(age)
        switch sex {
        case .man: return base + 5
        case .vrouw: return base - 161
        case .anders: return base - 78
        }
    }

    static func bmi(weightKg: Double, heightCm: Double) -> Double {
        guard heightCm > 0 else { return 0 }
        let m = heightCm / 100
        return weightKg / (m * m)
    }

    static func minimumIntake(for sex: Sex) -> Int {
        switch sex {
        case .man: minimumIntakeMen
        case .vrouw: minimumIntakeWomen
        case .anders: minimumIntakeOther
        }
    }

    /// Persoonlijk drinkdoel. Uitgangspunt van het Voedingscentrum is ongeveer 1,5–2 liter vocht per dag
    /// naast de voeding; we stemmen dat af op activiteit en werk, zonder starre universele norm.
    static func waterTarget(activity: ActivityLevel, workType: WorkType, hasFluidRestriction: Bool) -> Int {
        if hasFluidRestriction { return 1500 }
        var ml = 1500
        if activity == .gemiddeld || activity == .actief { ml += 250 }
        if workType == .lichamelijk { ml += 250 }
        return min(ml, 2250)
    }

    static func validate(_ input: PlanInput) -> [String] {
        var errors: [String] = []
        if !(14...110).contains(input.age) { errors.append("Vul een leeftijd tussen 14 en 110 jaar in.") }
        if !(120...230).contains(input.heightCm) { errors.append("Vul een lengte tussen 120 en 230 cm in.") }
        if !(35...300).contains(input.weightKg) { errors.append("Vul een gewicht tussen 35 en 300 kg in.") }
        if !(35...300).contains(input.targetWeightKg) { errors.append("Vul een streefgewicht tussen 35 en 300 kg in.") }
        return errors
    }

    static func makePlan(for input: PlanInput, now: Date = Date(), calendar: Calendar = .app) -> LifestylePlan {
        let bmrValue = bmr(weightKg: input.weightKg, heightCm: input.heightCm, age: input.age, sex: input.sex)
        var pal = input.activityLevel.pal
        if input.workType == .lichamelijk { pal += 0.1 }
        let tdee = bmrValue * pal
        let bmiValue = bmi(weightKg: input.weightKg, heightCm: input.heightCm)
        let targetBMI = bmi(weightKg: input.targetWeightKg, heightCm: input.heightCm)

        var steps: [String] = [
            "Ruststofwisseling (Mifflin-St Jeor): 10 × \(fmt(input.weightKg)) kg + 6,25 × \(fmt(input.heightCm)) cm − 5 × \(input.age) jaar \(sexTerm(input.sex)) = \(Int(bmrValue.rounded())) kcal.",
            "Activiteitsfactor \(fmt(pal, 2)) (\(input.activityLevel.label.lowercased())\(input.workType == .lichamelijk ? ", lichamelijk werk" : "")) → totale energiebehoefte ≈ \(Int(tdee.rounded())) kcal per dag.",
            "BMI: \(fmt(bmiValue)) (gewicht ÷ lengte²).",
        ]

        var referral: [String] = []
        if input.age < 18 { referral.append("Je bent jonger dan 18 jaar.") }
        if input.isPregnantOrBreastfeeding { referral.append("Je bent zwanger of geeft borstvoeding.") }
        if input.hasEatingDisorderHistory { referral.append("Je hebt (gehad) te maken met een eetprobleem.") }
        if input.hasNutritionCondition { referral.append("Je hebt een medische aandoening die je voeding beïnvloedt.") }
        if input.usesRelevantMedication { referral.append("Je gebruikt medicatie die relevant is voor gewicht of bloedsuiker.") }
        if bmiValue < 18.5 { referral.append("Je BMI is lager dan 18,5.") }

        var messages: [String] = []
        let wantsLoss = input.targetWeightKg < input.weightKg - 0.5
        var mode: PlanMode
        var deficit = 0
        var targetDateWarning: String?
        var realisticDate: Date?

        if !referral.isEmpty && wantsLoss {
            mode = .referral
            messages.append("Omdat afvallen in jouw situatie extra begeleiding vraagt, schrijft de app geen calorietekort voor. Bespreek een persoonlijk plan met je huisarts of een diëtist. De app helpt je wel met structuur, regelmatig en gezond eten, drinken, bewegen en slapen.")
        } else if !referral.isEmpty {
            mode = .referral
            messages.append("De app schrijft geen calorietekort voor en volgt een gezond eetpatroon op onderhoudsniveau. Overleg bij twijfel met je huisarts of diëtist.")
        } else if wantsLoss && bmiValue >= 20 {
            mode = .gradualLoss
            deficit = min(maxDeficit, Int((tdee * maxDeficitFraction).rounded()))
            if targetBMI < 18.5 {
                messages.append("Je streefgewicht geeft een BMI onder 18,5. Dat is te laag voor een gezond gewicht; overweeg een hoger streefgewicht.")
            }
        } else {
            mode = .maintenance
            if wantsLoss {
                messages.append("Je gewicht ligt al in of onder het gezonde gebied. De app richt zich op gezonde routines in plaats van afvallen.")
            }
        }

        var target = Int((tdee - Double(deficit)).rounded())
        let floor = max(minimumIntake(for: input.sex), Int(bmrValue.rounded()))
        if mode == .gradualLoss && target < floor {
            target = min(Int(tdee.rounded()), floor)
            deficit = max(0, Int(tdee.rounded()) - target)
            messages.append("Je dagdoel is begrensd op \(target) kcal zodat je niet onder je ruststofwisseling of een veilige ondergrens komt.")
            if deficit < 100 {
                mode = .maintenance
                deficit = 0
                target = Int(tdee.rounded())
                messages.append("Een verantwoord tekort is bij jouw energiebehoefte nauwelijks mogelijk. Focus op meer bewegen en gezonde routines; overleg eventueel met een diëtist.")
            }
        }
        target = Int((Double(target) / 10).rounded()) * 10

        let expectedPerWeek = mode == .gradualLoss ? min(maxSafeKgPerWeek, Double(deficit) * 7 / 7700) : 0
        if mode == .gradualLoss {
            steps.append("Voorzichtig tekort: \(deficit) kcal (maximaal 500 kcal en maximaal 20% van je behoefte) → dagdoel ≈ \(target) kcal.")
            steps.append("Verwacht tempo: ongeveer \(fmt(expectedPerWeek, 2)) kg per week (1 kg lichaamsvet ≈ 7.700 kcal). In de praktijk verloopt dit niet lineair.")
            let toLose = input.weightKg - input.targetWeightKg
            let weeksNeeded = Int((toLose / max(expectedPerWeek, 0.1)).rounded(.up))
            realisticDate = calendar.date(byAdding: .day, value: weeksNeeded * 7, to: now)
            if let chosen = input.targetDate {
                let weeksAvailable = max(1.0, Double(calendar.daysBetween(now, chosen)) / 7)
                let requiredRate = toLose / weeksAvailable
                if requiredRate > maxSafeKgPerWeek {
                    targetDateWarning = "Je streefdatum vraagt \(fmt(requiredRate, 2)) kg per week. Dat is sneller dan verantwoord. Een realistischere datum is rond \(DutchFormat.date(realisticDate ?? chosen))."
                }
            }
        } else {
            steps.append("Geen calorietekort: dagrichtlijn ≈ \(target) kcal op onderhoudsniveau.")
        }

        // Eiwit: 1,0 g per kg; bij een hoge BMI rekenen we met het gewicht bij BMI 25 als referentie.
        let referenceWeight = bmiValue > 30 ? 25 * pow(input.heightCm / 100, 2) : input.weightKg
        let protein = Int((referenceWeight * 1.0).rounded())
        steps.append("Eiwit: ongeveer \(protein) g per dag (1 g per kg\(bmiValue > 30 ? " referentiegewicht" : " lichaamsgewicht")). Vezels: 30–40 g, groente 250 g en 2 porties fruit (Schijf van Vijf).")

        let water = waterTarget(activity: input.activityLevel, workType: input.workType, hasFluidRestriction: input.hasFluidRestriction)
        if input.hasFluidRestriction {
            messages.append("Je gaf aan een vochtbeperking te hebben. Stel je drinkdoel in volgens het advies van je arts.")
        }

        return LifestylePlan(mode: mode, bmr: Int(bmrValue.rounded()), tdee: Int(tdee.rounded()), calorieTarget: target,
                             deficit: deficit, proteinGrams: protein, fiberGrams: 30, waterTargetMl: water,
                             bmi: bmiValue, expectedKgPerWeek: expectedPerWeek, realisticTargetDate: realisticDate,
                             targetDateWarning: targetDateWarning, messages: messages, referralReasons: referral,
                             calculationSteps: steps)
    }

    private static func sexTerm(_ sex: Sex) -> String {
        switch sex {
        case .man: "+ 5"
        case .vrouw: "− 161"
        case .anders: "− 78 (gemiddelde)"
        }
    }

    private static func fmt(_ value: Double, _ digits: Int = 1) -> String { DutchFormat.decimal(value, digits: digits) }
}
