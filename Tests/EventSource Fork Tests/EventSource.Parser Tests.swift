import EventSource
import Testing

@Suite(.timeLimit(.minutes(1))) struct `EventSource.Parser Tests` {}

extension `EventSource.Parser Tests` {
    static func read(_ text: String, _ parser: EventSource.Parser = EventSource.Parser()) async -> [String] {
        for byte in text.utf8 { await parser.consume(byte) }
        var events: [String] = []
        while let event = await parser.getNextEvent() {
            events.append("\(event.id ?? "-") \(event.event ?? "-") \(event.data.debugDescription) \(event.retry.map(String.init) ?? "-")")
        }
        return events
    }

    @Test func `an event tells the fields its own block has`() async {
        let text = "id: 1\nevent: message\nretry: 5\ndata: a\n\ndata: b\n\nevent\nid\ndata: c\n\n"
        #expect(await Self.read(text) == [#"1 message "a" 5"#, #"- - "b" -"#, #"  "c" -"#])
    }

    @Test func `a block with an ID or a type and no data gives an event with empty data`() async {
        let parser = EventSource.Parser()
        #expect(await Self.read("id: 7\n\nevent: a\n\nretry: 5\n\n: b\n\n", parser) == [#"7 - "" -"#, #"- a "" -"#])
        #expect(await parser.getLastEventId() == "7")
    }

    @Test func `an event that the end of the stream cuts off is not given, and its ID does not count`() async {
        let parser = EventSource.Parser()
        #expect(await Self.read("id: 1\ndata: a\n\nid: 2\ndata: b\n", parser) == [#"1 - "a" -"#])
        await parser.finish()
        #expect(await parser.getNextEvent() == nil)
        #expect(await parser.getLastEventId() == "1")
        #expect(await Self.read("\u{FEFF}data: c\n\n", parser) == [#"- - "c" -"#])
    }

    @Test func `a byte-order mark counts at the start of a stream alone`() async {
        #expect(await Self.read("\u{FEFF}data: a\n\n\u{FEFF}data: b\n\n") == [#"- - "a" -"#])
    }

    @Test(arguments: [("0", 0), ("+5", 3000), ("-1", 3000), ("007", 7), ("18446744073709551615", Int.max)])
    func `a retry field counts when it holds digits alone`(value: String, milliseconds: Int) async {
        let parser = EventSource.Parser()
        _ = await Self.read("retry: \(value)\n", parser)
        #expect(await parser.getReconnectionTime() == milliseconds)
    }
}
