#if AsyncHTTPClient
    import Foundation
    import NIOCore

    #if canImport(FoundationNetworking)
        import FoundationNetworking
    #endif

    protocol EventSourceByteStreamingBackend: Sendable {
        func execute(
            _ request: URLRequest,
            timeout: TimeAmount
        ) async throws -> (response: HTTPURLResponse, bytes: AsyncThrowingStream<UInt8, any Swift.Error>)
    }
#endif
