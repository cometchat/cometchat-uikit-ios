import Foundation

// Sample VALUES for the call log, below the pure layer — the same reasoning as
// Group+Samples: a CometChatUI file cannot import CometChatUIPreview without a cycle.
//
// Values only — parties, kinds, statuses, instants, seconds. Never a formatted date or a
// "1:05 m": the row's text is the text mapper's to write, so a fixture cannot disagree with
// it. Every direction comes from `ChatCallDirection.of`, so a fixture cannot disagree with
// the rule either. The logged-in user is `ChatCallLog.sampleLoggedInUID`.

extension ChatCallLog {
    /// The user every sample is seen by.
    public static let sampleLoggedInUID = "me"

    /// A fixed "now" for anything that compares dates — 14 October 2026, 10:13 UTC — so a
    /// story or snapshot does not change with the calendar.
    public static let sampleNow: Date = sampleDate(2026, 10, 14, 10, 13)

    private static let me = ChatCallParty(id: "me", name: "Me")
    private static let alice = ChatCallParty(id: "alice", name: "Alice Kim",
                                             avatarURL: URL(string: "poc://avatar/alice"))
    private static let bob = ChatCallParty(id: "bob", name: "Bob Okafor")
    private static let carla = ChatCallParty(id: "carla", name: "Carla Mendes",
                                             avatarURL: URL(string: "poc://avatar/carla"))
    private static let dan = ChatCallParty(id: "dan", name: "Dan Weiss")
    private static let erin = ChatCallParty(id: "erin", name: "Erin Walsh")
    private static let design = ChatCallParty(id: "design", name: "Design Team",
                                              avatarURL: URL(string: "poc://avatar/design"),
                                              isGroup: true)

    /// One of each direction, both kinds, a group call and one from an earlier year.
    public static let samples: [ChatCallLog] = [
        sample("s1", from: me, to: alice, .voice, .ended, at: sampleDate(2026, 10, 14, 9, 41),
               seconds: 65),
        sample("s2", from: bob, to: me, .video, .ended, at: sampleDate(2026, 10, 13, 18, 2),
               seconds: 312),
        sample("s3", from: carla, to: me, .voice, .unanswered, at: sampleDate(2026, 10, 12, 8, 30)),
        sample("s4", from: me, to: dan, .video, .cancelled, at: sampleDate(2026, 10, 10, 21, 15)),
        sample("s5", from: alice, to: design, .voice, .ended, at: sampleDate(2026, 10, 9, 14, 0),
               seconds: 1_800,
               participants: [
                   .init(id: "alice", name: "Alice Kim", avatarURL: URL(string: "poc://avatar/alice"),
                         durationSeconds: 1_800),
                   .init(id: "me", name: "Me", durationSeconds: 1_745),
                   .init(id: "bob", name: "Bob Okafor", durationSeconds: 0),
               ],
               recordings: [
                   .init(id: "rec-1", url: URL(string: "poc://recording/1"),
                         startedAt: sampleDate(2026, 10, 9, 14, 2), durationSeconds: 1_620),
               ]),
        sample("s6", from: bob, to: me, .voice, .rejected, at: sampleDate(2026, 10, 2, 11, 5)),
        sample("s7", from: erin, to: me, .voice, .ended, at: sampleDate(2025, 3, 2, 16, 45),
               seconds: 42),
    ]

    /// Where the row breaks: a name that cannot fit, no avatar, scripts that are not Latin,
    /// a call of zero seconds.
    public static let sampleExtremes: [ChatCallLog] = [
        sample("x1", from: ChatCallParty(id: "long", name: "Maximiliana Alessandra Wolfeschlegel"
                                         + "steinhausenberger-Montgomery of Northumberland"),
               to: me, .video, .missed, at: sampleDate(2026, 10, 14, 7, 0)),
        sample("x2", from: me, to: ChatCallParty(id: "noavatar", name: "Nora"), .voice, .busy,
               at: sampleDate(2026, 10, 14, 6, 0), seconds: 0),
        sample("x3", from: ChatCallParty(id: "jp", name: "山田 太郎"), to: me, .voice, .ended,
               at: sampleDate(2026, 10, 13, 6, 0), seconds: 3_725),
        sample("x4", from: ChatCallParty(id: "ar", name: "ليلى حداد"), to: me, .video, .cancelled,
               at: sampleDate(2026, 10, 13, 5, 0)),
    ]

    /// `count` distinct logs, newest first, a minute apart — for paging and scroll tests.
    public static func sampleMany(_ count: Int) -> [ChatCallLog] {
        (0..<count).map { index in
            let other = ChatCallParty(id: "u\(index)", name: "User \(index)")
            let outgoing = index % 3 == 0
            return sample("m\(index)", from: outgoing ? me : other, to: outgoing ? other : me,
                          index % 2 == 0 ? .voice : .video,
                          index % 5 == 4 ? .unanswered : .ended,
                          at: sampleNow.addingTimeInterval(TimeInterval(-60 * (index + 1))),
                          seconds: index % 5 == 4 ? nil : 30 + index)
        }
    }

    private static func sample(_ sessionID: String, from initiator: ChatCallParty,
                               to receiver: ChatCallParty, _ kind: CallKind,
                               _ status: ChatCallLogStatus, at initiatedAt: Date,
                               seconds: Int? = nil,
                               participants: [ChatCallParticipant] = [],
                               recordings: [ChatCallRecording] = []) -> ChatCallLog {
        ChatCallLog(sessionID: sessionID, initiator: initiator, receiver: receiver, kind: kind,
                    status: status,
                    direction: .of(initiatorUID: initiator.id, status: status,
                                   loggedInUID: sampleLoggedInUID),
                    initiatedAt: initiatedAt,
                    endedAt: seconds.map { initiatedAt.addingTimeInterval(TimeInterval($0)) },
                    durationSeconds: seconds, participants: participants, recordings: recordings)
    }

    private static func sampleDate(_ year: Int, _ month: Int, _ day: Int,
                                   _ hour: Int, _ minute: Int) -> Date {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar.date(from: DateComponents(year: year, month: month, day: day,
                                                  hour: hour, minute: minute))!
    }
}
