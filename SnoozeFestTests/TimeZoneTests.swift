import Foundation
import Testing
@testable import SnoozeFest

/// Stored dates are local midnights; travel must not move them to another day.
struct TimeZoneTests {
    let newYork = TimeZone(identifier: "America/New_York")!
    let santoDomingo = TimeZone(identifier: "America/Santo_Domingo")!
    let tokyo = TimeZone(identifier: "Asia/Tokyo")!

    func calendar(_ zone: TimeZone) -> Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = zone
        return c
    }

    func midnight(_ y: Int, _ m: Int, _ d: Int, in zone: TimeZone) -> Date {
        calendar(zone).date(from: DateComponents(year: y, month: m, day: d))!
    }

    @Test func keepsDatesAlreadyAtLocalMidnight() {
        let date = midnight(2026, 11, 20, in: newYork)
        #expect(Day.rebased(date, from: nil, in: calendar(newYork)) == date)
        // Summer (EDT) dates are still New York midnights in winter.
        let summer = midnight(2026, 7, 4, in: newYork)
        #expect(Day.rebased(summer, from: santoDomingo, in: calendar(newYork)) == summer)
    }

    @Test func nightsLoggedAbroadKeepTheirDayBackHome() {
        // Logged in the DR (UTC-4), now viewed in New York (EST, UTC-5): 11 PM the evening before.
        let loggedAbroad = midnight(2026, 11, 25, in: santoDomingo)
        let home = midnight(2026, 11, 25, in: newYork)
        #expect(Day.rebased(loggedAbroad, from: nil, in: calendar(newYork)) == home)
        #expect(Day.rebased(loggedAbroad, from: santoDomingo, in: calendar(newYork)) == home)
    }

    @Test func homeNightsKeepTheirDayAbroad() {
        let home = midnight(2026, 11, 18, in: newYork)
        let abroad = midnight(2026, 11, 18, in: santoDomingo)
        #expect(Day.rebased(home, from: nil, in: calendar(santoDomingo)) == abroad)
        #expect(Day.rebased(home, from: newYork, in: calendar(santoDomingo)) == abroad)
    }

    @Test func largeTimeDifferencesNeedTheKnownZone() {
        // 14 hours apart: rounding alone can't tell, the remembered zone can.
        let home = midnight(2026, 11, 18, in: newYork)
        #expect(Day.rebased(home, from: newYork, in: calendar(tokyo)) == midnight(2026, 11, 18, in: tokyo))
        let abroad = midnight(2026, 11, 18, in: tokyo)
        #expect(Day.rebased(abroad, from: tokyo, in: calendar(newYork)) == midnight(2026, 11, 18, in: newYork))
    }
}

struct BackupReminderTests {
    let today = Day.start(.now)

    @Test func dueFiveDaysAfterBackupOncePerDay() {
        #expect(!BackupReminder.isDue(lastBackup: Day.adding(-4, to: today), lastShown: nil, today: today))
        #expect(BackupReminder.isDue(lastBackup: Day.adding(-5, to: today), lastShown: nil, today: today))
        // Already shown today: not again until tomorrow.
        #expect(!BackupReminder.isDue(lastBackup: Day.adding(-5, to: today), lastShown: today, today: today))
        #expect(BackupReminder.isDue(lastBackup: Day.adding(-6, to: today), lastShown: Day.adding(-1, to: today), today: today))
    }

    @Test func firstRunStartsCountdownToday() throws {
        let defaults = try #require(UserDefaults(suiteName: "BackupReminderTests"))
        defaults.removePersistentDomain(forName: "BackupReminderTests")
        #expect(!BackupReminder.shouldShow(today: today, defaults: defaults))
        #expect(!BackupReminder.shouldShow(today: Day.adding(4, to: today), defaults: defaults))
        #expect(BackupReminder.shouldShow(today: Day.adding(5, to: today), defaults: defaults))
        #expect(!BackupReminder.shouldShow(today: Day.adding(5, to: today), defaults: defaults))
        #expect(BackupReminder.shouldShow(today: Day.adding(6, to: today), defaults: defaults))
        BackupReminder.recordBackup(on: Day.adding(6, to: today), defaults: defaults)
        #expect(!BackupReminder.shouldShow(today: Day.adding(10, to: today), defaults: defaults))
        #expect(BackupReminder.shouldShow(today: Day.adding(11, to: today), defaults: defaults))
    }
}
