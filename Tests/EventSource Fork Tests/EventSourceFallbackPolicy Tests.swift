#if AsyncHTTPClient && canImport(FoundationNetworking)
    import EventSource
    import Foundation
    import FoundationNetworking
    import Testing

    @Suite(.timeLimit(.minutes(1))) struct `EventSourceFallbackPolicy Tests` {}

    extension `EventSourceFallbackPolicy Tests` {
        @Test func `a source whose session fails goes on over AsyncHTTPClient alone`() async {
            let answers: [Stub.Answer] = [.response(200, type: "text/event-stream", "retry: 1\n\n"), .failure(.timedOut)]
            let source = Stub.source("127.0.0.1", answers, at: "http://")
            let (errors, error) = AsyncStream<String>.makeStream()
            source.onError = { error.yield($0.map { $0 is URLError ? "session" : "client" } ?? "ended") }
            var seen = errors.makeAsyncIterator()
            #expect(await seen.next() == "ended")
            #expect(await seen.next() == "client")
            #expect(await seen.next() == "client")
            await source.close()
            #expect(Stub.requests("127.0.0.1").count == 2)
        }
    }
#endif
