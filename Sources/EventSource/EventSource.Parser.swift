import WHATWG_HTML
import WHATWG_HTML_Server_Sent_Events

extension EventSource {
    public actor Parser {
        private var reading = Reading()

        public init() {}
    }
}

extension EventSource.Parser {
    public func consume(_ byte: UInt8) {
        reading.consume(byte)
    }

    public func getNextEvent() -> EventSource.Event? {
        reading.next()
    }

    public func getLastEventId() -> String {
        reading.source.lastEventID?.description ?? ""
    }

    public func getReconnectionTime() -> Int {
        reading.milliseconds
    }

    public func finish() {
        reading.finish()
    }
}
