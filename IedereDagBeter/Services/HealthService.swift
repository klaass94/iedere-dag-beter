import Foundation
import HealthKit

enum HealthServiceError: LocalizedError {
    case unavailable
    case notAuthorized(String)

    var errorDescription: String? {
        switch self {
        case .unavailable:
            "Apple Gezondheid is niet beschikbaar op dit apparaat."
        case .notAuthorized(let detail):
            "Geen toegang tot Apple Gezondheid. Controleer de toestemming in Instellingen > Gezondheid > Gegevenstoegang en apparaten. (\(detail))"
        }
    }
}

/// Optionele koppeling met Apple Gezondheid. De app werkt volledig zonder.
/// Let op: voor HealthKit moet de capability "HealthKit" aan het target zijn toegevoegd (zie README).
final class HealthService {
    static let shared = HealthService()
    private let store = HKHealthStore()

    static var isAvailable: Bool { HKHealthStore.isHealthDataAvailable() }

    private var readTypes: Set<HKObjectType> {
        var set = Set<HKObjectType>()
        if let steps = HKObjectType.quantityType(forIdentifier: .stepCount) { set.insert(steps) }
        if let distance = HKObjectType.quantityType(forIdentifier: .distanceWalkingRunning) { set.insert(distance) }
        if let exercise = HKObjectType.quantityType(forIdentifier: .appleExerciseTime) { set.insert(exercise) }
        if let mass = HKObjectType.quantityType(forIdentifier: .bodyMass) { set.insert(mass) }
        return set
    }

    func requestAuthorization() async throws {
        guard Self.isAvailable else { throw HealthServiceError.unavailable }
        var share = Set<HKSampleType>()
        if let mass = HKObjectType.quantityType(forIdentifier: .bodyMass) { share.insert(mass) }
        do {
            try await store.requestAuthorization(toShare: share, read: readTypes)
        } catch {
            throw HealthServiceError.notAuthorized(error.localizedDescription)
        }
    }

    func sum(_ identifier: HKQuantityTypeIdentifier, unit: HKUnit, on day: Date) async throws -> Double {
        guard Self.isAvailable, let type = HKQuantityType.quantityType(forIdentifier: identifier) else {
            throw HealthServiceError.unavailable
        }
        let calendar = Calendar.app
        let start = calendar.startOfDay(for: day)
        let end = calendar.addingDays(1, to: start)
        let predicate = HKQuery.predicateForSamples(withStart: start, end: end, options: .strictStartDate)
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKStatisticsQuery(quantityType: type, quantitySamplePredicate: predicate, options: .cumulativeSum) { _, stats, error in
                if let error, (error as? HKError)?.code != .errorNoData {
                    continuation.resume(throwing: HealthServiceError.notAuthorized(error.localizedDescription))
                    return
                }
                continuation.resume(returning: stats?.sumQuantity()?.doubleValue(for: unit) ?? 0)
            }
            store.execute(query)
        }
    }

    func stepsToday() async throws -> Int {
        Int(try await sum(.stepCount, unit: .count(), on: Date()))
    }

    func walkingKilometersToday() async throws -> Double {
        try await sum(.distanceWalkingRunning, unit: .meterUnit(with: .kilo), on: Date())
    }

    func exerciseMinutesToday() async throws -> Int {
        Int(try await sum(.appleExerciseTime, unit: .minute(), on: Date()))
    }

    func latestWeight() async throws -> (date: Date, kg: Double)? {
        guard Self.isAvailable, let type = HKQuantityType.quantityType(forIdentifier: .bodyMass) else {
            throw HealthServiceError.unavailable
        }
        let sort = NSSortDescriptor(key: HKSampleSortIdentifierStartDate, ascending: false)
        return try await withCheckedThrowingContinuation { continuation in
            let query = HKSampleQuery(sampleType: type, predicate: nil, limit: 1, sortDescriptors: [sort]) { _, samples, error in
                if let error {
                    continuation.resume(throwing: HealthServiceError.notAuthorized(error.localizedDescription))
                    return
                }
                guard let sample = samples?.first as? HKQuantitySample else {
                    continuation.resume(returning: nil)
                    return
                }
                continuation.resume(returning: (sample.startDate, sample.quantity.doubleValue(for: .gramUnit(with: .kilo))))
            }
            store.execute(query)
        }
    }

    func saveWeight(kg: Double, date: Date) async throws {
        guard Self.isAvailable, let type = HKQuantityType.quantityType(forIdentifier: .bodyMass) else {
            throw HealthServiceError.unavailable
        }
        let sample = HKQuantitySample(type: type, quantity: HKQuantity(unit: .gramUnit(with: .kilo), doubleValue: kg), start: date, end: date)
        try await store.save(sample)
    }
}
