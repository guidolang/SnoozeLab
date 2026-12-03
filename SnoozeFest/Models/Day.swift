import Foundation

/// Helpers for working with calendar days. Every stored date in the app is the
/// local start of day of the *morning* a night ended ("recorded morning of").
enum Day {
    static var calendar: Calendar { Calendar.current }

    static func start(_ date: Date) -> Date {
        calendar.startOfDay(for: date)
    }

    static var today: Date { start(.now) }

    static func adding(_ days: Int, to date: Date) -> Date {
        calendar.date(byAdding: .day, value: days, to: start(date)) ?? date
    }

    /// Whole days from `a` to `b` (positive when `b` is later).
    static func between(_ a: Date, _ b: Date) -> Int {
        calendar.dateComponents([.day], from: start(a), to: start(b)).day ?? 0
    }

    /// Moves a stored day to the same calendar day in `calendar`'s time zone.
    ///
    /// Stored dates are local midnights, so after the phone changes time zone (travel)
    /// they sit at an odd hour and no longer match `start(_:)` of any day.
    /// - A date that is already a midnight in `calendar` is kept.
    /// - A midnight in `previous` (the zone the data was last kept in) keeps its calendar day.
    /// - Otherwise (zone unknown) it rounds to the nearest midnight, which is exact for
    ///   any time difference under 12 hours.
    static func rebased(_ date: Date, from previous: TimeZone?, in calendar: Calendar) -> Date {
        let start = calendar.startOfDay(for: date)
        if start == date { return date }
        if let previous {
            var old = calendar
            old.timeZone = previous
            if old.startOfDay(for: date) == date {
                let ymd = old.dateComponents([.year, .month, .day], from: date)
                if let moved = calendar.date(from: ymd) { return moved }
            }
        }
        guard let next = calendar.date(byAdding: .day, value: 1, to: start) else { return start }
        return date.timeIntervalSince(start) < next.timeIntervalSince(date) ? start : next
    }

    /// Unlogged mornings after the first logged one, up to and including `today`.
    static func unloggedMornings(logged: Set<Date>, through today: Date) -> [Date] {
        guard let first = logged.min() else { return [] }
        var missing: [Date] = []
        var day = adding(1, to: first)
        while day <= today {
            if !logged.contains(day) { missing.append(day) }
            day = adding(1, to: day)
        }
        return missing
    }

    private static let isoFormatter: DateFormatter = {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }()

    static func iso(_ date: Date) -> String {
        isoFormatter.timeZone = calendar.timeZone
        return isoFormatter.string(from: date)
    }

    static func parseISO(_ string: String) -> Date? {
        isoFormatter.timeZone = calendar.timeZone
        return isoFormatter.date(from: string.trimmingCharacters(in: .whitespaces)).map(start)
    }

    /// "Night of Mon, Apr 1 → Tue, Apr 2"
    static func nightLabel(forMorning morning: Date) -> String {
        let evening = adding(-1, to: morning)
        let style = Date.FormatStyle().weekday(.abbreviated).month(.abbreviated).day()
        return "\(evening.formatted(style)) → \(morning.formatted(style))"
    }
}

extension Double {
    /// Formats hours compactly: 9 → "9", 9.25 → "9.25", 9.5 → "9.5".
    var hoursText: String {
        formatted(.number.precision(.fractionLength(0...2)))
    }
}
