import EventSource
import Foundation
import Testing

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

@Suite(.timeLimit(.minutes(1))) struct `EventSource Tests` {}

extension `EventSource Tests` {
    static func log(_ source: EventSource) -> AsyncStream<String> {
        let (log, entry) = AsyncStream<String>.makeStream()
        source.onOpen = { entry.yield("open \(await source.readyState)") }
        source.onMessage = { event in entry.yield("message \(event.data)") }
        source.onError = { error in
            let kind =
                switch error {
                case nil: "ended"
                case let error as EventSourceError: "\(error)"
                case let error as URLError: "URLError \(error.code.rawValue)"
                case let error?: "\(type(of: error))"
                }
            let state = await source.readyState
            entry.yield("error \(kind) \(state)")
            if state == .closed { entry.finish() }
        }
        return log
    }

    static func whole(_ host: String, _ answers: [Stub.Answer]) async -> [String] {
        var entries: [String] = []
        for await entry in log(Stub.source(host, answers)) { entries.append(entry) }
        return entries
    }

    static func stream(_ text: String) -> Stub.Answer {
        .response(200, type: "text/event-stream; charset=utf-8", text)
    }

    @Test func `a source reconnects from the last ID after an end and after a failure, and stops at 204`() async {
        let entries = await Self.whole(
            "reconnects",
            [
                Self.stream("retry: 1\nid: é1\ndata: a\n\nid: 2\ndata: cut"),
                .failure(.userAuthenticationRequired),
                Self.stream("data: b\n\n"),
                .response(204, type: nil, ""),
            ]
        )
        #expect(
            entries == [
                "open open", "message a", "error ended connecting",
                "error URLError \(URLError.Code.userAuthenticationRequired.rawValue) connecting",
                "open open", "message b", "error ended connecting",
                "error invalidHTTPStatus(204) closed",
            ]
        )
        let requests = Stub.requests("reconnects")
        #expect(requests.map { $0.value(forHTTPHeaderField: "Last-Event-ID") } == [nil, "é1", "é1", "é1"])
        #expect(requests.allSatisfy { $0.value(forHTTPHeaderField: "Accept") == "text/event-stream" })
        #expect(requests.allSatisfy { $0.value(forHTTPHeaderField: "Cache-Control") == nil })
    }

    @Test(arguments: [
        ("missing", Stub.Answer.response(404, type: "text/event-stream", ""), "invalidHTTPStatus(404)"),
        ("plain", .response(200, type: "text/plain", ""), "invalidContentType(Optional(\"text/plain\"))"),
        ("alike", .response(200, type: "text/event-streams", ""), "invalidContentType(Optional(\"text/event-streams\"))"),
        ("none", .response(200, type: nil, ""), "invalidContentType(nil)"),
    ])
    func `another status or type closes the source`(host: String, answer: Stub.Answer, error: String) async {
        #expect(await Self.whole(host, [answer]) == ["error \(error) closed"])
        #expect(Stub.requests(host).count == 1)
    }

    @Test func `a source closed by a handler gives nothing more`() async {
        let source = Stub.source("closed", [.endless("data: a\n\ndata: b\n\n"), .failure(.unknown)])
        let (log, entry) = AsyncStream<String>.makeStream()
        source.onError = { _ in entry.yield("error") }
        source.onMessage = { event in
            entry.yield(event.data)
            await source.close()
            entry.finish()
        }
        var entries: [String] = []
        for await next in log { entries.append(next) }
        #expect(entries == ["a"])
        #expect(await source.readyState == .closed)
    }

    @Test func `a handler can be read, and nil removes it`() async {
        let source = Stub.source("handlers", [.endless("")])
        source.onOpen = {}
        #expect(source.onOpen != nil)
        source.onOpen = nil
        #expect(source.onOpen == nil)
        await source.close()
    }
}
