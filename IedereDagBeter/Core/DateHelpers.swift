import Foundation

extension Calendar {
    /// Gregoriaanse kalender met maandag als eerste dag en de actuele tijdzone.
    /// Wordt telkens opnieuw opgebouwd zodat tijdzonewijzigingen direct worden meegenomen.
    static var app: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = Locale(identifier: "nl_NL")
        calendar.timeZone = .current
        calendar.firstWeekday = 2
        calendar.minimumDaysInFirstWeek = 4
        return calendar
    }

    /// Maandag 00:00 van de week waarin `date` valt.
    func startOfWeek(for date: Date) -> Date {
        let weekday = component(.weekday, from: date) // 1 = zondag
        let daysFromMonday = (weekday + 5) % 7
        let start = startOfDay(for: date)
        return self.date(byAdding: .day, value: -daysFromMonday, to: start) ?? start
    }

    /// Tijdstip op een bepaalde dag, op basis van minuten na middernacht.
    /// Gebruikt `bySettingHour` zodat zomer-/wintertijd correct wordt afgehandeld.
    func date(on day: Date, minutes: Int) -> Date {
        let clamped = max(0, min(minutes, 23 * 60 + 59))
        return self.date(bySettingHour: clamped / 60, minute: clamped % 60, second: 0, of: day)
            ?? startOfDay(for: day).addingTimeInterval(TimeInterval(clamped * 60))
    }

    func minutesOfDay(_ date: Date) -> Int {
        let c = dateComponents([.hour, .minute], from: date)
        return (c.hour ?? 0) * 60 + (c.minute ?? 0)
    }

    func addingDays(_ days: Int, to date: Date) -> Date {
        self.date(byAdding: .day, value: days, to: date) ?? date
    }

    func daysBetween(_ from: Date, _ to: Date) -> Int {
        dateComponents([.day], from: startOfDay(for: from), to: startOfDay(for: to)).day ?? 0
    }
}

/// Stabiele, tijdzone-onafhankelijke sleutel voor een kalenderdag: "2026-12-14".
enum DayKey {
    static func key(for date: Date, calendar: Calendar = .app) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    static func date(from key: String, calendar: Calendar = .app) -> Date? {
        let parts = key.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3 else { return nil }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    static func weekKey(for date: Date, calendar: Calendar = .app) -> String {
        key(for: calendar.startOfWeek(for: date), calendar: calendar)
    }

    static var today: String { key(for: Date()) }
}

enum DutchFormat {
    static let weekdayNames = ["zondag", "maandag", "dinsdag", "woensdag", "donderdag", "vrijdag", "zaterdag"]

    /// Weekdag volgens Calendar (1 = zondag ... 7 = zaterdag).
    static func weekdayName(_ weekday: Int) -> String {
        guard (1...7).contains(weekday) else { return "" }
        return weekdayNames[weekday - 1]
    }

    static func time(minutes: Int) -> String {
        let m = ((minutes % 1440) + 1440) % 1440
        return String(format: "%02d:%02d", m / 60, m % 60)
    }

    static func time(_ date: Date) -> String {
        time(minutes: Calendar.app.minutesOfDay(date))
    }

    static func dayTitle(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "nl_NL")
        f.timeZone = .current
        f.dateFormat = "EEEE d MMMM"
        return f.string(from: date)
    }

    static func shortDay(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "nl_NL")
        f.timeZone = .current
        f.dateFormat = "EEE d MMM"
        return f.string(from: date)
    }

    static func date(_ date: Date) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: "nl_NL")
        f.timeZone = .current
        f.dateStyle = .medium
        return f.string(from: date)
    }

    static func kg(_ value: Double) -> String {
        String(format: "%.1f kg", value).replacingOccurrences(of: ".", with: ",")
    }

    static func decimal(_ value: Double, digits: Int = 1) -> String {
        String(format: "%.\(digits)f", value).replacingOccurrences(of: ".", with: ",")
    }

    static func liters(_ ml: Int) -> String {
        if ml < 1000 { return "\(ml) ml" }
        return decimal(Double(ml) / 1000, digits: 2).replacingOccurrences(of: ",00", with: "") + " l"
    }

    static func duration(minutes: Int) -> String {
        let h = minutes / 60, m = minutes % 60
        if h == 0 { return "\(m) min" }
        return m == 0 ? "\(h) uur" : "\(h) u \(m) min"
    }
}

/// Deterministische pseudo-randomgenerator (SplitMix64) zodat menu's reproduceerbaar zijn.
struct SeededGenerator: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E37_79B9_7F4A_7C15 }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

extension String {
    /// Stabiele hash (FNV-1a), onafhankelijk van de random seeding van `Hasher`.
    var stableHash: UInt64 {
        var hash: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in utf8 {
            hash ^= UInt64(byte)
            hash = hash &* 0x100_0000_01b3
        }
        return hash
    }
}
