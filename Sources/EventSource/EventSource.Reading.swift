import WHATWG_HTML
import WHATWG_HTML_Server_Sent_Events

extension EventSource {
    struct Reading {
        var source = WHATWG.HTML.Event.Source(form: .written)

        var line: [UInt8] = []

        var events: ArraySlice<Event> = []
    }
}

extension EventSource.Reading {
    mutating func consume(_ byte: UInt8) {
        line.append(byte)
        guard byte == 0x0A || byte == 0x0D else { return }
        for case .event(let event) in source.receive(line) {
            if let event = EventSource.Event(event) { events.append(event) }
        }
        line.removeAll(keepingCapacity: true)
    }

    mutating func next() -> EventSource.Event? {
        events.popFirst()
    }

    mutating func finish() {
        line.removeAll(keepingCapacity: true)
        source.reestablish()
    }

    var milliseconds: Int {
        Int(clamping: source.reconnectionTime.attoseconds / 1_000_000_000_000_000)
    }
}
