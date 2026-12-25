import EventSource
import Foundation

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

final class Server: URLProtocol {
    nonisolated(unsafe) static var answers: [String: [(kind: String?, bytes: [UInt8])]] = [:]
    nonisolated(unsafe) static var asked: [String: [String]] = [:]
    nonisolated(unsafe) static var ready: [String: DispatchSemaphore] = [:]
    static let lock = NSLock()

    static func conversation(_ input: Conversation) async -> String {
        let refused = input.kinds.firstIndex { $0?.lowercased().hasPrefix("text/event-stream") != true } ?? input.kinds.count
        let calm = input.streams.map { stream in stream.retimed { $0.count > 2 || $0 == [0x30] || $0 == [0x30, 0x30] } }
        lock.withLock {
            answers[input.name] = [("text/event-stream", Array("retry: 1\n\n".utf8))] + zip(input.kinds, calm).map { kind, stream in
                (kind, kind?.lowercased().hasPrefix("text/event-stream") == true ? stream.bytes : [])
            }
            asked[input.name] = []
            ready[input.name] = DispatchSemaphore(value: 0)
        }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [Server.self]
        let (log, entry) = AsyncStream<String>.makeStream()
        let source = EventSource(request: URLRequest(url: URL(string: "http://\(input.name)/")!), configuration: configuration)
        source.onMessage = { entry.yield(Reading.described($0)) }
        source.onError = { error in
            guard let error else { return }
            let requests = lock.withLock { asked[input.name] ?? [] }.prefix(refused + 2)
            entry.yield((requests + ["error \(error)"]).joined(separator: "\n"))
            entry.finish()
        }
        for _ in 1...10 { _ = await source.readyState }
        lock.withLock { ready[input.name] }?.signal()
        var entries: [String] = []
        for await line in log { entries.append(line) }
        await source.close()
        return lock.withLock {
            answers[input.name] = nil
            ready[input.name] = nil
            asked[input.name] = nil
            return entries.joined(separator: "\n")
        }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let host = request.url?.host ?? ""
        let fields = (request.allHTTPHeaderFields ?? [:]).sorted { $0.key < $1.key }.map { "\($0.key)=\($0.value)" }
        let answer = Self.lock.withLock {
            Self.asked[host]?.append("asked \(fields)")
            return Self.answers[host]?.isEmpty == false ? Self.answers[host]?.removeFirst() : nil
        }
        let response = HTTPURLResponse(
            url: request.url!,
            statusCode: answer == nil ? 404 : 200,
            httpVersion: "HTTP/1.1",
            headerFields: answer?.kind.map { ["Content-Type": $0] } ?? [:]
        )!
        let ready = Self.lock.withLock { Self.ready[host] }
        ready?.wait()
        ready?.signal()
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(answer?.bytes ?? []))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}
