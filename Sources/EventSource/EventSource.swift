#if os(WASI)
    public actor EventSource {}
#else
    public import Foundation
    import HTTP
    import HTTP_Client
    import HTTP_Client_Server_Sent_Events
    import IETF_RFC_9110
    import Synchronization
    import WHATWG_HTML
    import WHATWG_HTML_Server_Sent_Events

    #if canImport(FoundationNetworking)
        public import FoundationNetworking
    #endif

    public actor EventSource {
        public let request: URLRequest

        public private(set) var readyState: ReadyState = .connecting

        public var maximumFinalizationEventCount: Int = 100

        // SAFETY: a lock, because the handlers are read and set outside the actor without await. Each access copies one closure.
        private let handlers = Mutex(Handlers())

        private let transport: Transport

        private var connection: Task<Void, Never>?

        public init(request: URLRequest, configuration: URLSessionConfiguration = .default) {
            self.request = request
            self.transport = Transport(request, configuration: configuration)
            Task { await self.open() }
        }
    }

    extension EventSource {
        public init(url: URL) {
            var request = URLRequest(url: url)
            request.setValue("text/event-stream", forHTTPHeaderField: "Accept")
            request.setValue("no-cache", forHTTPHeaderField: "Cache-Control")
            self.init(request: request)
        }

        public var url: URL? { request.url }

        public func close() {
            readyState = .closed
            connection?.cancel()
            connection = nil
        }
    }

    extension EventSource {
        nonisolated public var onOpen: (@concurrent @Sendable () async -> Void)? {
            get { handlers.withLock(\.open) }
            set { handlers.withLock { $0.open = newValue } }
        }

        nonisolated public var onMessage: (@concurrent @Sendable (Event) async -> Void)? {
            get { handlers.withLock(\.message) }
            set { handlers.withLock { $0.message = newValue } }
        }

        nonisolated public var onError: (@concurrent @Sendable ((any Swift.Error)?) async -> Void)? {
            get { handlers.withLock(\.error) }
            set { handlers.withLock { $0.error = newValue } }
        }
    }

    extension EventSource {
        private func open() {
            guard readyState != .closed else { return }
            connection = Task { await connect() }
        }

        private func connect() async {
            defer { transport.close() }
            var updates = transport.connection.makeAsyncIterator()
            do throws(WHATWG.HTML.Event.Source.Connection.Error) {
                while let update = try await updates.next(), readyState != .closed {
                    await tell(update)
                }
                await fail(.invalidHTTPStatus(204))
            } catch {
                guard case .refused(let refusal) = error else { return }
                await fail(EventSourceError(refusal))
            }
        }

        private func tell(_ update: WHATWG.HTML.Event.Source.Connection.Update) async {
            switch update {
            case .opened:
                readyState = .open
                await onOpen?()

            case .event(let event):
                if let event = Event(event) { await onMessage?(event) }

            case .comment:
                break

            case .reconnecting(_, .ended):
                readyState = .connecting
                await onError?(nil)

            case .reconnecting:
                readyState = .connecting
                await onError?(transport.failure)
            }
        }

        private func fail(_ error: EventSourceError) async {
            guard readyState != .closed else { return }
            readyState = .closed
            await onError?(error)
        }
    }
#endif
