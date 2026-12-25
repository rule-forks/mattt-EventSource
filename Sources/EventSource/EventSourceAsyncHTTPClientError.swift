#if AsyncHTTPClient
    enum EventSourceAsyncHTTPClientError: Swift.Error {
        case invalidRequestURL

        case invalidResponse
    }
#endif
