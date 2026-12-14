import Foundation
import UserNotifications

struct NotificationSettings: Equatable {
    var meals = true
    var snacks = true
    var water = true
    var movement = true
    var motivation = true
    var reflection = true
    var weekPrep = true
    var weight = true
    var sleep = true

    init() {}

    init(profile: UserProfile) {
        meals = profile.notifyMeals
        snacks = profile.notifySnacks
        water = profile.notifyWater
        movement = profile.notifyMovement
        motivation = profile.notifyMotivation
        reflection = profile.notifyReflection
        weekPrep = profile.notifyWeekPrep
        weight = profile.notifyWeight
        sleep = profile.notifySleep
    }

    func allows(_ category: ActivityCategory) -> Bool {
        switch category {
        case .opstaan: meals || motivation
        case .ontbijt, .lunch, .avondeten: meals
        case .tussendoor: snacks
        case .water: water
        case .bewegen: movement
        case .motivatie: motivation
        case .reflectie: reflection
        case .ontspannen: sleep
        case .slapen: false // geen melding op het moment zelf: niet storen rond bedtijd
        case .wegen: weight
        case .weekvoorbereiding: weekPrep
        }
    }
}

struct ActivitySnapshot: Equatable {
    var id: String
    var dayKey: String
    var date: Date
    var title: String
    var category: ActivityCategory
    var status: ActivityStatus
    var reminder: Bool
    var waterMl: Int
    var mealName: String?
}

struct NotificationSpec: Equatable {
    var identifier: String
    var date: Date
    var title: String
    var body: String
    var categoryIdentifier: String
    var activityID: String?
}

/// Pure planningslogica voor lokale meldingen (testbaar zonder UserNotifications).
enum NotificationPlanner {
    /// iOS staat maximaal 64 geplande meldingen per app toe. We blijven daar ruim onder.
    static let maxPending = 60
    static let activityPrefix = "act-"
    static let managedPrefixes = ["act-", "motivatie-", "fallback-"]

    static func specs(activities: [ActivitySnapshot], now: Date, settings: NotificationSettings, firstName: String,
                      quietWindows: [DateInterval], motivation: [(date: Date, text: String)],
                      fallbackDate: Date?) -> [NotificationSpec] {
        func isQuiet(_ date: Date) -> Bool { quietWindows.contains { $0.contains(date) } }

        var specs: [NotificationSpec] = []
        for activity in activities where activity.date > now && activity.status.isOpen && activity.reminder
            && settings.allows(activity.category) && !isQuiet(activity.date) {
            let content = text(for: activity, firstName: firstName)
            specs.append(NotificationSpec(identifier: activityPrefix + activity.id, date: activity.date,
                                          title: content.title, body: content.body,
                                          categoryIdentifier: activity.category == .water ? NotificationCategoryID.water : NotificationCategoryID.activity,
                                          activityID: activity.id))
        }
        if settings.motivation {
            for item in motivation where item.date > now && !isQuiet(item.date) {
                specs.append(NotificationSpec(identifier: "motivatie-\(DayKey.key(for: item.date))", date: item.date,
                                              title: "Iedere dag beter", body: item.text,
                                              categoryIdentifier: NotificationCategoryID.info, activityID: nil))
            }
        }

        // Unieke identifiers (voorkomt dubbele meldingen) en respecteer de iOS-limiet.
        var seen = Set<String>()
        var result = specs.sorted { $0.date < $1.date }.filter { seen.insert($0.identifier).inserted }
        result = Array(result.prefix(maxPending - 1))

        // Rolling scheduling: na de laatste geplande melding een herinnering om de app te openen,
        // zodat de planning (en de volgende meldingen) weer wordt bijgewerkt.
        if let fallbackDate, fallbackDate > now, !isQuiet(fallbackDate) {
            result.append(NotificationSpec(identifier: "fallback-open", date: fallbackDate, title: "Je nieuwe dag staat klaar",
                                           body: "Open de app om je planning en herinneringen voor de komende dagen bij te werken.",
                                           categoryIdentifier: NotificationCategoryID.info, activityID: nil))
        }
        return result
    }

    static func text(for a: ActivitySnapshot, firstName: String) -> (title: String, body: String) {
        let name = firstName.isEmpty ? "" : " \(firstName)"
        let meal = a.mealName.map { $0.prefix(1).lowercased() + $0.dropFirst() }
        switch a.category {
        case .opstaan:
            if let meal { return ("Goedemorgen\(name)! ☀️", "Vandaag staat \(meal) op het ontbijtmenu.") }
            return ("Goedemorgen\(name)! ☀️", "Je dagplanning staat voor je klaar. Begin met een glas water.")
        case .ontbijt: return ("Tijd voor je ontbijt", meal.map { "Op het menu: \($0)." } ?? a.title)
        case .lunch: return ("Het is lunchtijd!", meal.map { "Vandaag eet je \($0)." } ?? a.title)
        case .avondeten: return ("Tijd voor het avondeten", meal.map { "Op het menu: \($0)." } ?? a.title)
        case .tussendoor: return ("Tijd voor een tussendoortje", meal.map { "\($0.prefix(1).uppercased() + $0.dropFirst())." } ?? a.title)
        case .water: return ("Tijd voor een glas water 💧", "Drink ongeveer \(a.waterMl) ml.")
        case .bewegen: return ("Even bewegen?", "\(a.title). Een kleine stap is ook een mooie stap.")
        case .reflectie: return ("Hoe ging je dag?", "Drie korte vragen, ongeveer een minuut.")
        case .ontspannen: return ("Rustig aan doen", "Over een uur is het bedtijd. Tijd om te ontspannen.")
        case .wegen: return ("Weegmoment", "Weeg je vóór het ontbijt, zo meet je steeds op dezelfde manier.")
        case .weekvoorbereiding: return ("Weekvoorbereiding", "Bekijk je nieuwe weekmenu en je boodschappenlijst.")
        case .slapen, .motivatie: return ("Iedere dag beter", a.title)
        }
    }
}

enum NotificationCategoryID {
    static let activity = "ACTIVITY"
    static let water = "WATER"
    static let info = "INFO"
}

enum NotificationActionID {
    static let done = "DONE"
    static let later = "LATER"
}

/// Koppeling met UserNotifications. Alle meldingen zijn lokaal; er is geen server nodig.
final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationService()

    private let center = UNUserNotificationCenter.current()

    /// Wordt door de AppStore ingesteld om acties (Afgerond / Later / openen) te verwerken.
    var actionHandler: (@MainActor (_ activityID: String, _ action: String) -> Void)?

    func configure() {
        center.delegate = self
        let done = UNNotificationAction(identifier: NotificationActionID.done, title: "Afgerond", options: [])
        let drank = UNNotificationAction(identifier: NotificationActionID.done, title: "Gedronken", options: [])
        let later = UNNotificationAction(identifier: NotificationActionID.later, title: "Herinner me over 15 min", options: [])
        center.setNotificationCategories([
            UNNotificationCategory(identifier: NotificationCategoryID.activity, actions: [done, later], intentIdentifiers: [], options: []),
            UNNotificationCategory(identifier: NotificationCategoryID.water, actions: [drank, later], intentIdentifiers: [], options: []),
            UNNotificationCategory(identifier: NotificationCategoryID.info, actions: [], intentIdentifiers: [], options: []),
        ])
    }

    func requestAuthorization() async -> Bool {
        (try? await center.requestAuthorization(options: [.alert, .sound, .badge])) ?? false
    }

    func authorizationStatus() async -> UNAuthorizationStatus {
        await center.notificationSettings().authorizationStatus
    }

    /// Vervangt alle door de app beheerde meldingen door de nieuwe set (geen dubbele meldingen).
    func apply(_ specs: [NotificationSpec], calendar: Calendar = .app) async {
        let pending = await center.pendingNotificationRequests()
        let managed = pending.map(\.identifier).filter { id in NotificationPlanner.managedPrefixes.contains { id.hasPrefix($0) } }
        center.removePendingNotificationRequests(withIdentifiers: managed)

        let status = await authorizationStatus()
        guard status == .authorized || status == .provisional else { return }

        for spec in specs {
            let content = UNMutableNotificationContent()
            content.title = spec.title
            content.body = spec.body
            content.sound = .default
            content.categoryIdentifier = spec.categoryIdentifier
            content.threadIdentifier = spec.categoryIdentifier
            if let activityID = spec.activityID { content.userInfo = ["activityID": activityID] }
            // Kalendercomponenten in de lokale tijdzone: iOS houdt zelf rekening met zomer-/wintertijd.
            let components = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: spec.date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: spec.identifier, content: content, trigger: trigger))
        }
    }

    func removeAll() {
        center.removeAllPendingNotificationRequests()
        center.removeAllDeliveredNotifications()
    }

    // MARK: UNUserNotificationCenterDelegate

    func userNotificationCenter(_ center: UNUserNotificationCenter, willPresent notification: UNNotification,
                                withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void) {
        completionHandler([.banner, .sound, .list])
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter, didReceive response: UNNotificationResponse,
                                withCompletionHandler completionHandler: @escaping () -> Void) {
        let activityID = response.notification.request.content.userInfo["activityID"] as? String
        let action = response.actionIdentifier
        Task { @MainActor in
            if let activityID { self.actionHandler?(activityID, action) }
            completionHandler()
        }
    }
}
