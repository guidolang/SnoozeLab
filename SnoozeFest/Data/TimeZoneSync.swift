import Foundation
import SwiftData

/// Keeps stored dates on local midnights when the phone changes time zone.
///
/// Dates are stored as the local start of the wake-up morning. Travelling shifts the
/// local clock, so those instants no longer line up with today's days and recorded
/// nights look unlogged. On launch and whenever the time zone may have changed, every
/// stored date is moved to the same calendar day in the current zone.
enum TimeZoneSync {
    /// The time zone the stored dates were last aligned to.
    static let timeZoneKey = "dataTimeZone"

    static func run(_ context: ModelContext, defaults: UserDefaults = .standard) {
        NSTimeZone.resetSystemTimeZone()
        let calendar = Calendar.current
        let current = calendar.timeZone
        // Unknown on first run (data from before this fix): rebasing then rounds to the nearest midnight.
        let previous = defaults.string(forKey: timeZoneKey).flatMap(TimeZone.init(identifier:))

        guard let entries = try? context.fetch(FetchDescriptor<SleepEntry>()),
              let interventions = try? context.fetch(FetchDescriptor<Intervention>()) else { return }

        // A night shifted by travel was hidden, so a night on its corrected day was most likely
        // re-entered as a stand-in. The original, logged that morning, wins; the stand-in goes.
        var moves: [(SleepEntry, Date)] = []
        for entry in entries {
            let day = Day.rebased(entry.date, from: previous, in: calendar)
            if day != entry.date { moves.append((entry, day)) }
        }
        let movedDays = Set(moves.map(\.1))
        var changed = !moves.isEmpty
        for standIn in entries where movedDays.contains(standIn.date) && !moves.contains(where: { $0.0 === standIn }) {
            if let original = moves.first(where: { $0.1 == standIn.date })?.0, original.note.isEmpty {
                original.note = standIn.note
            }
            context.delete(standIn)
        }
        // Save deletions first so the moved dates don't collide with the unique date constraint.
        if changed { try? context.save() }
        var taken = Set<Date>()
        for (entry, day) in moves where taken.insert(day).inserted {
            entry.date = day
        }
        for intervention in interventions {
            let day = Day.rebased(intervention.date, from: previous, in: calendar)
            guard day != intervention.date else { continue }
            intervention.date = day
            changed = true
        }
        if changed { try? context.save() }
        defaults.set(current.identifier, forKey: timeZoneKey)
    }
}
