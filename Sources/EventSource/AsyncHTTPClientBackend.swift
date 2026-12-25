#if AsyncHTTPClient
    import AsyncHTTPClient
    import Foundation
    import NIOCore
    import NIOHTTP1

    #if canImport(FoundationNetworking)
        import FoundationNetworking
    #endif

    struct AsyncHTTPClientBackend {}

    extension AsyncHTTPClientBackend: EventSourceByteStreamingBackend {
        func execute(
            _ request: URLRequest,
            timeout: TimeAmount
        ) async throws -> (response: HTTPURLResponse, bytes: AsyncThrowingStream<UInt8, any Swift.Error>) {
            guard let url = request.url else { throw EventSourceAsyncHTTPClientError.invalidRequestURL }
            let client = HTTPClient()
            do {
                let response = try await client.execute(HTTPClientRequest(request, to: url), timeout: timeout)
                guard
                    let head = HTTPURLResponse(
                        url: url,
                        statusCode: Int(response.status.code),
                        httpVersion: nil,
                        headerFields: Dictionary(response.headers.map { ($0.name, $0.value) }) { "\($0), \($1)" }
                    )
                else { throw EventSourceAsyncHTTPClientError.invalidResponse }
                return (head, bytes(of: response.body, over: client))
            } catch {
                await shutdown(client)
                throw error
            }
        }
    }

    extension AsyncHTTPClientBackend {
        func execute(
            _ request: URLRequest,
            within timeout: TimeInterval
        ) async throws -> (response: HTTPURLResponse, bytes: AsyncThrowingStream<UInt8, any Swift.Error>) {
            try await execute(request, timeout: .nanoseconds(Int64(min(max(1, timeout), 9_000_000_000) * 1_000_000_000)))
        }

        private func bytes(
            of body: HTTPClientResponse.Body,
            over client: HTTPClient
        ) -> AsyncThrowingStream<UInt8, any Swift.Error> {
            AsyncThrowingStream { continuation in
                let task = Task {
                    do {
                        for try await chunk in body {
                            for byte in chunk.readableBytesView { continuation.yield(byte) }
                        }
                        continuation.finish()
                    } catch {
                        continuation.finish(throwing: error)
                    }
                    await shutdown(client)
                }
                continuation.onTermination = { _ in task.cancel() }
            }
        }

        private func shutdown(_ client: HTTPClient) async {
            do {
                try await client.shutdown()
            } catch {
                return
            }
        }
    }
#endif
