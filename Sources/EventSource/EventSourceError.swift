public import Foundation
import IETF_RFC_9110
import WHATWG_HTML
import WHATWG_HTML_Server_Sent_Events

public enum EventSourceError: Swift.Error, LocalizedError {
    case invalidHTTPStatus(Int)

    case invalidContentType(String?)
}

extension EventSourceError {
    public var errorDescription: String {
        switch self {
        case .invalidHTTPStatus(let code): "Invalid HTTP response status code: \(code)"
        case .invalidContentType(let type?): "Invalid Content-Type for SSE: \(type)"
        case .invalidContentType(nil): "Missing Content-Type header in SSE response"
        }
    }
}

extension EventSourceError {
    init(_ refusal: WHATWG.HTML.Event.Source.Refusal) {
        switch refusal {
        case .status(let status): self = .invalidHTTPStatus(Int(status.code))
        case .contentType(let field): self = .invalidContentType(field?.description)
        }
    }
}
