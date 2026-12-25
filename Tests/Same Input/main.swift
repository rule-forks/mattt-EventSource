import EventSource

Same(
    make: Conversation.init,
    show: \.shown,
    causes: Conversation.causes,
    operations: [
        ("parse a stream to its end", { input in try waited { await Reading.whole(input.streams[0].bytes) } }),
        ("parse a stream and look before its end", { input in try waited { await Reading.open(input.streams[0].bytes) } }),
        ("parse streams one after another", { input in try waited { await Reading.successive(input.streams.map(\.bytes)) } }),
        ("read events from a sequence of bytes", { input in try waited { try await Reading.sequence(input.streams[0].bytes) } }),
        ("connect, and connect again", { input in try waited { await Server.conversation(input) } }),
    ]
).run()
