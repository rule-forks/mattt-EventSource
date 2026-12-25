#if !os(WASI)
    import Byte
    import Foundation
    import HTTP
    import HTTP_Client
    import HTTP_Client_Server_Sent_Events
    import IETF_RFC_9110
    import WHATWG_HTML
    import WHATWG_HTML_Server_Sent_Events

    #if canImport(FoundationNetworking)
        import FoundationNetworking
    #endif

    extension EventSource {
        actor Transport {
            let request: URLRequest

            let session: URLSession

            private(set) var failure: (any Swift.Error)?

            #if AsyncHTTPClient && canImport(FoundationNetworking)
                private var hasFallenBack = false
            #endif

            init(_ request: URLRequest, configuration: URLSessionConfiguration) {
                self.request = request
                self.session = URLSession(configuration: configuration)
            }
        }
    }

    extension EventSource.Transport {
        nonisolated var connection: WHATWG.HTML.Event.Source.Connection {
            WHATWG.HTML.Event.Source.Connection(
                over: HTTP.Client(
                    streaming: HTTP.Client.Streaming { request throws(HTTP.Client.Error) in try await self.answer(request) }
                ),
                IETF.RFC.`9110`.Message.Request(
                    method: .get,
                    target: IETF.RFC.`9110`.Target(unchecked: request.url?.absoluteString ?? "")
                ),
                from: WHATWG.HTML.Event.Source(form: .written),
                pause: WHATWG.HTML.Event.Source.Connection.Pause(ceiling: .zero, jitter: 0)
            )
        }

        nonisolated func close() {
            session.invalidateAndCancel()
        }

        private func answer(
            _ prepared: IETF.RFC.`9110`.Message.Request<[Byte]>
        ) async throws(HTTP.Client.Error) -> IETF.RFC.`9110`.Message.Response<HTTP.Client.Body> {
            var request = request
            if let id = prepared.headers[.lastEventID].last {
                request.setValue(id.description, forHTTPHeaderField: "Last-Event-ID")
            }
            do {
                return try await response(to: request)
            } catch {
                fail(error)
                throw .unreachable
            }
        }

        #if AsyncHTTPClient && canImport(FoundationNetworking)
            private func response(
                to request: URLRequest
            ) async throws -> IETF.RFC.`9110`.Message.Response<HTTP.Client.Body> {
                if !hasFallenBack {
                    do {
                        return try await loaded(request)
                    } catch {
                        fail(error)
                        guard hasFallenBack else { throw error }
                    }
                }
                let timeout = session.configuration.timeoutIntervalForResource
                let answer = try await AsyncHTTPClientBackend().execute(request, within: timeout)
                return IETF.RFC.`9110`.Message.Response(answer.response, content: lines(of: answer.bytes))
            }
        #else
            private func response(
                to request: URLRequest
            ) async throws -> IETF.RFC.`9110`.Message.Response<HTTP.Client.Body> {
                try await loaded(request)
            }
        #endif

        private func fail(_ error: any Swift.Error) {
            failure = error
            #if AsyncHTTPClient && canImport(FoundationNetworking)
                if EventSourceFallbackPolicy.shouldFallback(useAsyncHTTPClientOnLinux: hasFallenBack, error: error) {
                    hasFallenBack = true
                }
            #endif
        }
    }

    extension EventSource.Transport {
        #if canImport(FoundationNetworking)
            private func loaded(
                _ request: URLRequest
            ) async throws -> IETF.RFC.`9110`.Message.Response<HTTP.Client.Body> {
                let (responses, response) = AsyncThrowingStream<URLResponse, any Swift.Error>.makeStream()
                let (chunks, chunk) = AsyncThrowingStream<Data, any Swift.Error>.makeStream()
                let session = URLSession(
                    configuration: session.configuration,
                    delegate: Receiver(response: response, chunk: chunk),
                    delegateQueue: nil
                )
                chunk.onTermination = { _ in session.invalidateAndCancel() }
                session.dataTask(with: request).resume()
                for try await response in responses {
                    return IETF.RFC.`9110`.Message.Response(response, content: body(of: chunks))
                }
                throw CancellationError()
            }

            private func body(of chunks: AsyncThrowingStream<Data, any Swift.Error>) -> HTTP.Client.Body {
                HTTP.Client.Body {
                    var iterator = chunks.makeAsyncIterator()
                    return HTTP.Client.Reader { () async throws(HTTP.Client.Error) -> [Byte]? in
                        do {
                            return try await iterator.next(isolation: #isolation)?.map(Byte.init(bitPattern:))
                        } catch {
                            await self.fail(error)
                            throw .interrupted
                        }
                    }
                }
            }
        #else
            private func loaded(
                _ request: URLRequest
            ) async throws -> IETF.RFC.`9110`.Message.Response<HTTP.Client.Body> {
                let (bytes, response) = try await session.bytes(for: request)
                return IETF.RFC.`9110`.Message.Response(response, content: lines(of: bytes))
            }
        #endif

        private func lines<Bytes: AsyncSequence & Sendable>(of bytes: Bytes) -> HTTP.Client.Body where Bytes.Element == UInt8 {
            HTTP.Client.Body {
                var iterator = bytes.makeAsyncIterator()
                return HTTP.Client.Reader { () async throws(HTTP.Client.Error) -> [Byte]? in
                    var line: [Byte] = []
                    do {
                        while let byte = try await iterator.next(isolation: #isolation) {
                            line.append(Byte(bitPattern: byte))
                            if byte == 0x0A || byte == 0x0D { break }
                        }
                    } catch {
                        await self.fail(error)
                        throw .interrupted
                    }
                    return line.isEmpty ? nil : line
                }
            }
        }
    }
#endif
