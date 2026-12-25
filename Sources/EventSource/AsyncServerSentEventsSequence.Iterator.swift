extension AsyncServerSentEventsSequence {
    public struct Iterator: AsyncIteratorProtocol {
        var base: Base.AsyncIterator

        var reading = EventSource.Reading()

        init(base: Base.AsyncIterator) {
            self.base = base
        }
    }
}

extension AsyncServerSentEventsSequence.Iterator {
    @concurrent public mutating func next() async throws -> EventSource.Event? {
        while true {
            if let event = reading.next() { return event }
            guard let byte = try await base.next() else {
                reading.finish()
                return nil
            }
            reading.consume(byte)
        }
    }
}
