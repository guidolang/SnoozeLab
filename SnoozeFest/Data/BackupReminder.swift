import Foundation
import SwiftUI
import UniformTypeIdentifiers

/// Reminds every few days to save a CSV backup.
///
/// Days are kept as "yyyy-MM-dd" strings so travel across time zones can't shift them.
enum BackupReminder {
    static let intervalDays = 5
    /// Day of the last saved backup.
    static let lastBackupKey = "lastBackupDay"
    /// Day the reminder was last shown, so it appears once a day at most (on the first open).
    static let lastShownKey = "backupReminderShownDay"

    /// Whether to show the reminder now: `intervalDays` after the last backup, once per day.
    static func isDue(lastBackup: Date, lastShown: Date?, today: Date) -> Bool {
        Day.between(lastBackup, today) >= intervalDays && lastShown.map { Day.between($0, today) > 0 } ?? true
    }

    /// Checks on opening the app; records the showing so it isn't repeated the same day.
    /// Before the first backup is recorded, the countdown starts today.
    static func shouldShow(today: Date, defaults: UserDefaults = .standard) -> Bool {
        guard let lastBackup = defaults.string(forKey: lastBackupKey).flatMap(Day.parseISO) else {
            recordBackup(on: today, defaults: defaults)
            return false
        }
        let lastShown = defaults.string(forKey: lastShownKey).flatMap(Day.parseISO)
        guard isDue(lastBackup: lastBackup, lastShown: lastShown, today: today) else { return false }
        defaults.set(Day.iso(today), forKey: lastShownKey)
        return true
    }

    static func recordBackup(on day: Date = Day.today, defaults: UserDefaults = .standard) {
        defaults.set(Day.iso(day), forKey: lastBackupKey)
    }

    static func lastBackup(defaults: UserDefaults = .standard) -> Date? {
        defaults.string(forKey: lastBackupKey).flatMap(Day.parseISO)
    }

    static var defaultFilename: String { "SnoozeFest-\(Day.iso(.now)).csv" }
}

/// The CSV export as a document for the Files "Save" dialog (`fileExporter`).
struct CSVDocument: FileDocument {
    static var readableContentTypes: [UTType] { [.commaSeparatedText] }

    var text: String

    init(_ content: CSVCodec.Content) {
        text = CSVCodec.encode(content)
    }

    init(configuration: ReadConfiguration) throws {
        text = configuration.file.regularFileContents.flatMap { String(data: $0, encoding: .utf8) } ?? ""
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}
