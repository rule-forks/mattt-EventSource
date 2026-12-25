#if AsyncHTTPClient
    import AsyncHTTPClient
    import Foundation
    import NIOHTTP1

    #if canImport(FoundationNetworking)
        import FoundationNetworking
    #endif

    extension HTTPClientRequest {
        init(_ request: URLRequest, to url: URL) {
            self.init(url: url.absoluteString)
            if let method = request.httpMethod { self.method = HTTPMethod(rawValue: method) }
            for (name, value) in request.allHTTPHeaderFields ?? [:] { headers.add(name: name, value: value) }
            if let body = request.httpBody { self.body = .bytes(body) }
        }
    }
#endif
