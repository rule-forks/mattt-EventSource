public struct AsyncServerSentEventsSequence<Base: AsyncSequence>: AsyncSequence where Base.Element == UInt8 {
    let base: Base

    public init(base: Base) {
        self.base = base
    }
}

extension AsyncServerSentEventsSequence {
    public typealias Element = EventSource.Event

    public typealias AsyncIterator = Iterator

    public func makeAsyncIterator() -> Iterator {
        Iterator(base: base.makeAsyncIterator())
    }
}
