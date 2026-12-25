#if canImport(FoundationNetworking)
    import Foundation
    import FoundationNetworking

    extension EventSource.Transport {
        final class Receiver: NSObject, Sendable {
            let response: AsyncThrowingStream<URLResponse, any Swift.Error>.Continuation

            let chunk: AsyncThrowingStream<Data, any Swift.Error>.Continuation

            init(
                response: AsyncThrowingStream<URLResponse, any Swift.Error>.Continuation,
                chunk: AsyncThrowingStream<Data, any Swift.Error>.Continuation
            ) {
                self.response = response
                self.chunk = chunk
            }
        }
    }

    extension EventSource.Transport.Receiver: URLSessionDataDelegate {
        func urlSession(
            _ session: URLSession,
            dataTask: URLSessionDataTask,
            didReceive response: URLResponse,
            completionHandler: @escaping @Sendable (URLSession.ResponseDisposition) -> Void
        ) {
            self.response.yield(response)
            completionHandler(.allow)
        }

        func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive data: Data) {
            chunk.yield(data)
        }

        func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: (any Swift.Error)?) {
            response.finish(throwing: error)
            chunk.finish(throwing: error)
        }
    }
#endif
