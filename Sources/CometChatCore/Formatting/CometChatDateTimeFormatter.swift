import Foundation

/// Android's `DateTimeFormatterCallback`: nine buckets, each returning `nil` for
/// "use the default".
///
/// Which buckets are asked depends on the toolkit, as it does on Android — the
/// SwiftUI message header asks only `otherDays` (as Compose does), the UIKit one
/// walks every bucket (as the View toolkit does). See `LastSeenText`.
public protocol CometChatDateTimeFormatter: Sendable {
    func time(_ date: Date) -> String?
    func today(_ date: Date) -> String?
    func yesterday(_ date: Date) -> String?
    func lastWeek(_ date: Date) -> String?
    func otherDays(_ date: Date) -> String?
    func minute(_ date: Date) -> String?
    func minutes(_ minutesAgo: Int, _ date: Date) -> String?
    func hour(_ date: Date) -> String?
    func hours(_ hoursAgo: Int, _ date: Date) -> String?
}

extension CometChatDateTimeFormatter {
    public func time(_ date: Date) -> String? { nil }
    public func today(_ date: Date) -> String? { nil }
    public func yesterday(_ date: Date) -> String? { nil }
    public func lastWeek(_ date: Date) -> String? { nil }
    public func otherDays(_ date: Date) -> String? { nil }
    public func minute(_ date: Date) -> String? { nil }
    public func minutes(_ minutesAgo: Int, _ date: Date) -> String? { nil }
    public func hour(_ date: Date) -> String? { nil }
    public func hours(_ hoursAgo: Int, _ date: Date) -> String? { nil }
}
