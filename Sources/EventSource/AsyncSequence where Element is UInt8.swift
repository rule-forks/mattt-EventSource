extension AsyncSequence where Element == UInt8 {
    public var events: AsyncServerSentEventsSequence<Self> {
        AsyncServerSentEventsSequence(base: self)
    }
}
