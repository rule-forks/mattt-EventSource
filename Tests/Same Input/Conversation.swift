struct Conversation {
    var streams: [Stream]
    var kinds: [String?]
    let name: String

    init(_ random: inout Random) {
        name = "h\(random.next())"
        streams = (0..<random.pick([1, 2, 2, 3])).map { _ in Stream(&random) }
        kinds = streams.map { _ in random.pick(Self.types) }
    }

    static let types: [String?] =
        Array(repeating: "text/event-stream", count: 60) + [
            "text/event-stream; charset=utf-8", "text/event-stream;charset=UTF-8", "Text/Event-Stream", "TEXT/EVENT-STREAM ; a=b",
            "text/event-streams", "text/event-stream-2", "text/plain", "application/json", "", nil,
        ]

    var shown: String {
        zip(streams, kinds).map { "\($1.debugDescription) \(String(decoding: $0.bytes, as: UTF8.self).debugDescription) \($0.bytes)" }.joined(separator: "\n")
    }

    static let causes: [(name: String, without: (Conversation) -> Conversation)] = [
        ("an event that the end of the stream cuts off", { $0.changed { $0.closed() } }),
        ("a byte-order mark after the start of the stream", { $0.changed { $0.unmarked() } }),
        ("a combining character after a colon, a space or a null", { $0.changed { $0.separated() } }),
        ("a retry time of zero or with a sign", { $0.changed { $0.retimed { $0.first == 0x2B || $0.allSatisfy { $0 == 0x30 } } } }),
        ("a retry time beyond Int", { $0.changed { $0.retimed { $0.count >= 19 } } }),
        ("a type that only starts with text/event-stream", { input in
            var input = input
            input.kinds = input.kinds.map { ["text/event-streams", "text/event-stream-2"].contains($0) ? "text/plain" : $0 }
            return input
        }),
    ]

    private func changed(_ change: (Stream) -> Stream) -> Conversation {
        var input = self
        input.streams = streams.map(change)
        return input
    }
}
