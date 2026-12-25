#if AsyncHTTPClient
    import Foundation

    #if canImport(FoundationNetworking)
        import FoundationNetworking
    #endif

    enum EventSourceFallbackPolicy {
    }

    extension EventSourceFallbackPolicy {
        static func shouldFallback(useAsyncHTTPClientOnLinux: Bool, error: any Swift.Error) -> Bool {
            guard !useAsyncHTTPClientOnLinux, let error = error as? URLError else { return false }
            return switch error.code {
            case .badURL, .unsupportedURL, .userAuthenticationRequired: false
            default: true
            }
        }
    }
#endif
