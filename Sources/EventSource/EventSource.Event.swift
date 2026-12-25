import WHATWG_HTML
import WHATWG_HTML_Server_Sent_Events

public typealias SSE = EventSource.Event

extension EventSource {
    public struct Event: Hashable, Identifiable, Codable, Sendable {
        public let id: String?

        public let event: String?

        public let data: String

        public let retry: Int?
    }
}

extension EventSource.Event {
    init?(_ event: WHATWG.HTML.Event.Stream.Event) {
        guard event.data != nil || event.id != nil || event.type != nil else { return nil }
        self.init(
            id: event.id?.description,
            event: event.type?.description,
            data: event.data ?? "",
            retry: event.retry.map(Int.init(clamping:))
        )
    }
}
