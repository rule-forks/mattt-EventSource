#if !os(WASI)
    import Foundation
    import HTTP_Client
    import IETF_RFC_9110

    #if canImport(FoundationNetworking)
        import FoundationNetworking
    #endif

    extension IETF.RFC.`9110`.Message.Response {
        init(_ response: URLResponse, content: Content) {
            let answer = response as? HTTPURLResponse
            self.init(
                status: IETF.RFC.`9110`.Status(answer?.statusCode ?? 0),
                headers: IETF.RFC.`9110`.Message.Headers(
                    answer?.value(forHTTPHeaderField: "Content-Type").map {
                        IETF.RFC.`9110`.Field(name: .contentType, value: .init(unchecked: $0))
                    }.map { [$0] } ?? []
                ),
                content: content
            )
        }
    }
#endif
