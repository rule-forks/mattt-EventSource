import EventSource
import Foundation
import Synchronization

#if canImport(FoundationNetworking)
    import FoundationNetworking
#endif

final class Stub: URLProtocol {
    enum Answer {
        case response(Int, type: String?, String)
        case endless(String)
        case failure(URLError.Code)
    }

    // SAFETY: a lock, because the loading system calls the stub without await. It holds each host's answers and requests.
    static let hosts = Mutex<[String: (answers: [Answer], requests: [URLRequest])]>([:])

    static func requests(_ host: String) -> [URLRequest] {
        hosts.withLock { $0[host]?.requests ?? [] }
    }

    static func source(_ host: String, _ answers: [Answer], at address: String = "https://") -> EventSource {
        hosts.withLock { $0[host] = (answers, []) }
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [Stub.self]
        configuration.timeoutIntervalForResource = 1
        var request = URLRequest(url: URL(string: "\(address)\(host):1/events")!)
        request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
        return EventSource(request: request, configuration: configuration)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let host = request.url?.host ?? ""
        let answer = Self.hosts.withLock { hosts -> Answer in
            hosts[host]?.requests.append(request)
            guard let answers = hosts[host]?.answers, answers.count > 1 else { return hosts[host]?.answers.first ?? .failure(.unknown) }
            return hosts[host]!.answers.removeFirst()
        }
        switch answer {
        case .failure(let code):
            client?.urlProtocol(self, didFailWithError: URLError(code))

        case .response(let status, let type, let text):
            respond(status, type, text)
            client?.urlProtocolDidFinishLoading(self)

        case .endless(let text):
            respond(200, "text/event-stream", text)
        }
    }

    private func respond(_ status: Int, _ type: String?, _ text: String) {
        let response = HTTPURLResponse(
            url: request.url!,
            statusCode: status,
            httpVersion: "HTTP/1.1",
            headerFields: type.map { ["Content-Type": $0] } ?? [:]
        )!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(text.utf8))
    }

    override func stopLoading() {}
}
