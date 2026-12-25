#if !os(WASI)
    extension EventSource {
        struct Handlers: Sendable {
            var open: (@concurrent @Sendable () async -> Void)?

            var message: (@concurrent @Sendable (Event) async -> Void)?

            var error: (@concurrent @Sendable ((any Swift.Error)?) async -> Void)?
        }
    }
#endif
