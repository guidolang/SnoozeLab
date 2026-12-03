import UserNotifications

/// The app icon badge: how many nights still need to be logged.
enum AppBadge {
    /// Days ahead to pre-schedule badge bumps for, so the count grows at midnight without the app open.
    static let daysAhead = 7

    /// `isTracking` is false before the first night is logged: there's nothing to count yet.
    static func update(unlogged: Int, isTracking: Bool, today: Date) async {
        let center = UNUserNotificationCenter.current()
        guard (try? await center.requestAuthorization(options: [.badge])) == true else { return }
        try? await center.setBadgeCount(unlogged)

        // Each midnight adds one more unlogged night. These silent, badge-only notifications
        // are replaced whenever the app updates the count again.
        let ids = (1...daysAhead).map { "badge-\($0)" }
        center.removePendingNotificationRequests(withIdentifiers: ids)
        guard isTracking else { return }
        for (offset, id) in zip(1...daysAhead, ids) {
            let content = UNMutableNotificationContent()
            content.badge = NSNumber(value: unlogged + offset)
            let morning = Day.adding(offset, to: today)
            let components = Day.calendar.dateComponents([.year, .month, .day, .hour, .minute], from: morning)
            let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
            try? await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
        }
    }
}
