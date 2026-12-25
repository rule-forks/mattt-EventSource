extension EventSource {
    public enum ReadyState: Int, Codable, Sendable, CustomStringConvertible {
        case connecting = 0

        case open = 1

        case closed = 2
    }
}

extension EventSource.ReadyState {
    public var description: String {
        switch self {
        case .connecting: "connecting"
        case .open: "open"
        case .closed: "closed"
        }
    }
}
