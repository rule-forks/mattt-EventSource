import EventSource

enum Reading {
    static func described(_ event: EventSource.Event) -> String {
        "\(event.id.debugDescription) \(event.event.debugDescription) \(event.data.debugDescription) \(event.retry.debugDescription)"
    }

    static func taken(from parser: EventSource.Parser) async -> [String] {
        var events: [String] = []
        while let event = await parser.getNextEvent() { events.append(described(event)) }
        return events + ["last \(await parser.getLastEventId().debugDescription) after \(await parser.getReconnectionTime())"]
    }

    static func whole(_ bytes: [UInt8]) async -> String { await successive([bytes]) }

    static func open(_ bytes: [UInt8]) async -> String {
        let parser = EventSource.Parser()
        for byte in bytes { await parser.consume(byte) }
        return await taken(from: parser).joined(separator: "\n")
    }

    static func successive(_ streams: [[UInt8]]) async -> String {
        let parser = EventSource.Parser()
        var found: [String] = []
        for bytes in streams {
            for byte in bytes { await parser.consume(byte) }
            await parser.finish()
            found += await taken(from: parser)
        }
        return found.joined(separator: "\n")
    }

    static func sequence(_ bytes: [UInt8]) async throws -> String {
        let source = AsyncStream<UInt8> { continuation in
            for byte in bytes { continuation.yield(byte) }
            continuation.finish()
        }
        var events: [String] = []
        for try await event in source.events { events.append(described(event)) }
        return events.joined(separator: "\n")
    }
}
