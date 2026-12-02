import Foundation
import CometChatSDK

/// SDK ⇢ pure, for the message-information sheet — and every "what does this line say" decision
/// it makes, so both toolkits draw the same text.
///
/// Public, unlike `MessageMapper`, because the UIKit toolkit's `dateTimeFormatter` ladder and
/// both toolkits' fixtures call it from outside Core. Pure functions: no session, no network.
///
/// The labels — "Read", "Delivered" — are ``CometChatStrings``; the mapper never joins a label to
/// a date, because the toolkits lay the two out in different places (v5's tail column).
public enum MessageReceiptMapper {

    /// Android's date pattern for a receipt (`ReceiptListItem.kt:149-152`; the Kotlin adapter's
    /// `SimpleDateFormat` with the same pattern) — a 12-hour clock and a comma, as Android writes it.
    public static let datePattern = "dd/M/yyyy, h:mm a"

    // MARK: - SDK ⇢ value

    /// An SDK receipt as a value — `0` stamps become `nil`, the sender goes through ``UserMapper``,
    /// and the SDK's string message id becomes an id (`Int(…) ?? 0`, as `SDKEventProxy` reads it).
    ///
    /// The SDK's stamps are `Double` **seconds** on iOS (Android's are milliseconds); nothing is
    /// divided. Safe off the main actor — the fetch bridge and the receipt listener call it on the
    /// SDK's queue.
    public static func map(_ r: CometChatSDK.MessageReceipt) -> ChatReceipt {
        ChatReceipt(messageID: Int(r.messageId) ?? 0,
                    senderUID: r.sender?.uid ?? "",
                    sender: r.sender.map(UserMapper.map),
                    deliveredAt: stamp(r.deliveredAt),
                    readAt: stamp(r.readAt))
    }

    /// The one-to-one receipt, synthesised from the message itself — Android's
    /// `createReceiptFromMessage` (`MessageInformationRepositoryImpl.kt:36-47`): the sender is the
    /// message's receiver, `readAt` is the message's, and `deliveredAt` is the message's — or its
    /// `readAt` when it was never stamped delivered.
    public static func receipt(from message: BaseMessage) -> ChatReceipt {
        let receiver = message.receiver as? CometChatSDK.User
        let delivered = message.deliveredAt == 0 ? message.readAt : message.deliveredAt
        return ChatReceipt(messageID: message.id,
                           senderUID: receiver?.uid ?? "",
                           sender: receiver.map(UserMapper.map),
                           deliveredAt: stamp(delivered),
                           readAt: stamp(message.readAt))
    }

    /// The kind of chat `message` belongs to — `receiverType` compared ignoring case
    /// (`CometChatMessageInformationViewModel.kt:121-125`); `nil` for anything else (MI1).
    public static func kind(of message: BaseMessage) -> MessageInformationConversationKind? {
        kind(receiverType: wireReceiverType(message))
    }

    /// The kind for a wire receiver type, ignoring case; `nil` for anything but `user` / `group`.
    public static func kind(receiverType: String?) -> MessageInformationConversationKind? {
        guard let receiverType else { return nil }
        return MessageInformationConversationKind(rawValue: receiverType.lowercased())
    }

    /// The SDK's receiver type as Android's string. A bare message the SDK built without one traps
    /// on `receiverType` (traps.md), so the receiver object answers first.
    static func wireReceiverType(_ message: BaseMessage) -> String? {
        if message.receiver is CometChatSDK.Group { return "group" }
        if message.receiver is CometChatSDK.User { return "user" }
        switch message.receiverType {
        case .user: return "user"
        case .group: return "group"
        @unknown default: return nil
        }
    }

    // MARK: - Text

    /// A receipt's date — ``datePattern`` in `locale` (Android's `Locale.getDefault()`).
    public static func dateText(_ date: Date, locale: Locale = .current,
                                timeZone: TimeZone = .current) -> String {
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = timeZone
        formatter.dateFormat = datePattern
        return formatter.string(from: date)
    }

    /// The UIKit toolkit's date (MI-D6): v5's `dateTimeFormatter` ladder first
    /// (`DateTimeFormatterUtils.getFormattedDateFromClosures`) — `minute`, `minutes`, `hour`,
    /// `hours`, `today`, `yesterday`, `lastWeek`, `otherDays`, the first answer wins — else
    /// ``dateText(_:locale:timeZone:)``. Pure, with an injected `now`.
    public static func dateText(_ date: Date, formatter: (any CometChatDateTimeFormatter)?,
                                now: Date = .now, calendar: Calendar = .current,
                                locale: Locale = .current) -> String {
        if let formatter, let answer = ladder(formatter, date, now: now, calendar: calendar) {
            return answer
        }
        return dateText(date, locale: locale, timeZone: calendar.timeZone)
    }

    /// v5's order, bucket by bucket (`DateTimeFormatterUtils.swift`): whole minutes elapsed, then
    /// whole hours, then today, yesterday, the last seven days, then any other day.
    static func ladder(_ f: any CometChatDateTimeFormatter, _ date: Date,
                       now: Date, calendar: Calendar) -> String? {
        let elapsed = now.timeIntervalSince(date)
        let minutes = Int(elapsed / 60)
        let hours = Int(elapsed / 3600)
        if minutes == 1, let s = f.minute(date) { return s }
        if minutes > 1, minutes < 60, let s = f.minutes(minutes, date) { return s }
        if hours == 1, let s = f.hour(date) { return s }
        if hours > 1, hours < 24, let s = f.hours(hours, date) { return s }
        if calendar.isDate(date, inSameDayAs: now), let s = f.today(date) { return s }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday), let s = f.yesterday(date) { return s }
        if let weekAgo = calendar.date(byAdding: .day, value: -7, to: now),
           date >= weekAgo, date <= now, let s = f.lastWeek(date) { return s }
        return f.otherDays(date)
    }

    /// The date under a row's "Read" — `nil` when the member has not read it: the row then draws
    /// no Read line (`ReceiptListItem.kt:76-88`; `MessageInformationAdapter.kt:154-176`). Never
    /// v5's `"---"`.
    public static func readLine(_ r: ChatReceipt, locale: Locale = .current) -> String? {
        r.readAt.map { dateText($0, locale: locale) }
    }

    /// The date under a row's "Delivered" — `nil` when it was not delivered: no Delivered line
    /// (`ReceiptListItem.kt:89-99`; `MessageInformationAdapter.kt:177-196`).
    public static func deliveredLine(_ r: ChatReceipt, locale: Locale = .current) -> String? {
        r.deliveredAt.map { dateText($0, locale: locale) }
    }

    // MARK: - Helpers

    /// SDK seconds → `Date`; `0` (the SDK's "never") → `nil`.
    static func stamp(_ seconds: Double) -> Date? {
        seconds > 0 ? Date(timeIntervalSince1970: seconds) : nil
    }
}
