# mattt-EventSource

A fork of [mattt/EventSource](https://github.com/mattt/EventSource) 1.6.1: its API over rule.codes' packages. Not affiliated with mattt.

The original is the work of mattt, under the MIT licence, and is available at the link above. Its code in this fork keeps that licence and its notice (`LICENSE-MIT`). rule.codes' own code is under the AGPL 3.0 only, so the package as a whole is under the AGPL 3.0 (`LICENSE`), or under the [commercial licence](https://rule.codes/licence), which is not on sale yet.

The API of [EventSource](https://github.com/mattt/EventSource) 1.6.1, a client for server-sent events, over rule.codes.

Code that is written against EventSource builds against this package when its manifest changes the lines below. The module is still `EventSource`. One difference can change what a program receives: an event that the end of the stream cuts off, before the empty line that ends it, is discarded, as the HTML standard asks. EventSource delivers it. Read [What differs](#what-differs-from-eventsource-161) first when your server ends its last event without an empty line.

| EventSource's name | What gives it here |
|---|---|
| `EventSource.Parser`, `events`, `AsyncServerSentEventsSequence` | [whatwg-html](https://github.com/rule-codes/whatwg-html), rule.codes' reader of the event stream format of the HTML standard |
| `EventSource`: opening, checking the answer, reconnecting, `Last-Event-ID` | The server-sent events connection of [http-client](https://github.com/rule-codes/http-client) |
| `URLRequest` and `URLSessionConfiguration` | Foundation's URLSession sends the request as you made it, with your configuration |
| The trait `AsyncHTTPClient` | [AsyncHTTPClient](https://github.com/rule-forks/swift-server-async-http-client), as in the original: on Linux, a connection that fails over URLSession goes on over AsyncHTTPClient. It stays, because its errors reach `onError` and its TLS is BoringSSL's, which rule.codes does not replace |

```swift
// The original
.package(url: "https://github.com/mattt/EventSource.git", from: "1.6.1")
.product(name: "EventSource", package: "EventSource")

// This fork
.package(url: "https://github.com/rule-forks/mattt-EventSource", branch: "main")
.product(name: "EventSource", package: "mattt-EventSource")
```

The trait keeps its name: `traits: ["AsyncHTTPClient"]` stands at the end of the `.package` line as before.

On Apple platforms the manifest also declares at least version 27 for each platform it builds for, because this package does:

```swift
platforms: [.macOS("27.0"), .iOS("27.0")]
```

SwiftPM names a package by the last part of its URL, so the `package:` name changes in every product the manifest takes from it. A target that takes EventSource by the name `"EventSource"` alone also changes to `.product(…)` as above.

Where another dependency still takes the original, the root package can point it here with a mirror, with the original's URL exactly as that dependency writes it, `.git` included. That works only once this package has version tags, because such a dependency asks for a version; until then the two cannot stand in one build:

```sh
swift package config set-mirror --original https://github.com/mattt/EventSource.git --mirror https://github.com/rule-forks/mattt-EventSource
```

On Apple platforms a mirror helps only where the package that takes the original declares version 27 too: SwiftPM refuses a package that depends on one with a higher minimum version than its own. Most libraries declare a lower one, and such a library needs a fork of its own before it can stand beside this one there. Linux has no such limit.

Name the branch `main`: there are no version tags until rule.codes' packages have theirs. It builds with Swift 6.4 for Linux and is made for macOS, iOS, tvOS, watchOS and visionOS 27. No rule.codes package depends on this one.

## What differs from EventSource 1.6.1

The public API is the same, declaration for declaration. Each difference in behaviour follows the [HTML standard](https://html.spec.whatwg.org/multipage/server-sent-events.html). `rule codes fork input` gives both packages the same streams and answers, made from a seed by `Tests/Same Input`, and finds these differences and no other:

- input `an event that the end of the stream cuts off`: discarded here, and its ID does not count for the next connection, so the server sends the event again. The standard: "Once the end of the file is reached, any pending data must be discarded." The original delivers it, also when the connection broke in the middle of the event. `Parser.finish()` ends the stream here and starts a new one.
- input `a byte-order mark after the start of the stream`: part of the text here. The standard has one, at the start of the stream. The original removes it from the start of each line.
- input `a retry time of zero or with a sign`: zero counts here, and a sign makes the field invalid, because the standard asks for ASCII digits alone. The original ignores zero and reads `+5` as 5.
- input `a retry time beyond Int`: the longest time an `Int` holds here, because the value is made of digits. The original ignores it.
- input `a combining character after a colon, a space or a null`: the colon still ends the field's name here, the space is still removed, and an ID with a null is still ignored, because the standard reads code points. The original compares whole characters and misses all three.
- input `a type that only starts with text/event-stream`: refused here, as `text/event-streams` is another type. The original accepts it.

These tests of the original fail. Each ends its stream without the empty line that ends an event, and expects the event:

- test `EventSourceTests.ParserTests.CommentAndLineTests.finalLineUnterminatedIsProcessedByCurrentFinishLogic()`: its own comment says that the standard discards the event.
- test `EventSourceTests.ParserTests.CommentAndLineTests.mixedCommentsAndEvents()`: the second event is cut off.
- test `EventSourceTests.ParserTests.RetryFieldTests.retryWithData()`: the one event is cut off.
- test `EventSourceTests.AsyncEventsSequenceTests.eventWithAllFields()`: the one event is cut off.
- test `EventSourceTests.AsyncEventsSequenceTests.multipleEventsParsing()`: the second event is cut off. The test then reads it from the array and ends its process.
- test `EventSourceTests.AsyncEventsSequenceTests.CommentTests.comments()`: the one event is cut off.
- test `EventSourceTests.AsyncEventsSequenceTests.MultilineDataTests.multipleDataLines()`: the one event is cut off.
- test `EventSourceTests.AsyncEventsSequenceTests.RetryFieldTests.retryWithData()`: the one event is cut off.
- test `EventSourceTests.IntegrationTests.EventSourceAPITests.tokenStreaming()`: the third event is cut off.
- test `EventSourceTests.IntegrationTests.URLSessionBytesAPITests.decodeTokenChunks()` on macOS: the third event is cut off. The test then reads it from the array and ends its process.
- test `EventSourceTests.IntegrationTests.URLSessionBytesAPITests.postRequestIntegration()` on macOS: the third event is cut off.
- test `EventSourceTests.IntegrationTests.URLSessionBytesAPITests.parseSSEEvents()` on macOS: the second event is cut off. The test then reads it from the array and ends its process.
- test `EventSourceTests.IntegrationTests.URLSessionBytesAPITests.complexSSEEvent()` on macOS: the second event is cut off. The test then reads it from the array and ends its process.
- test `EventSourceTests.IntegrationTests.URLSessionBytesAPITests.realWorldStreaming()` on macOS: the second event is cut off.

One more fails for the same rule on the ID:

- test `EventSourceTests.ParserTests.EventFieldTests.eventWithID()`: it asks for the last event ID after `id: 123` and before the empty line. Here the ID counts at the empty line, as the standard's steps for browsers say: an ID that counts before its event is complete makes the server skip that event when the stream breaks there.

What neither comparison shows:

- An answer that is refused, for its status or its type, delivers no event here. On Linux the original can still deliver the events in it, before or after it reports the refusal, can call `onError` once more with `nil`, can send one more request, and can call `onOpen` after the first events: which of these happens differs from run to run.
- `onOpen`, `onMessage` and `onError` can be read, and setting one to `nil` removes it, as the standard says of event handlers. In the original, reading one ends the process, and setting `nil` does nothing. A handler set here also counts at once.
- `readyState` is already `.connecting` or `.closed` when `onError` is called, in the order of the standard. The original changes it afterwards.
- `maximumFinalizationEventCount` keeps its value and has no effect, because the end of a stream delivers no event.
- With the trait `AsyncHTTPClient` on Linux, a connection that breaks in the middle of a stream calls `onError` and waits the reconnection time before it goes on over AsyncHTTPClient. The original goes on at once, without telling.

## Notice

The names, tests and API of EventSource are Mattt's, under the MIT licence in `LICENSE-MIT`.

## License

- rule.codes' own code: the AGPL 3.0 only (`LICENSE`), or the [commercial licence](https://rule.codes/licence), which is not on sale yet.
- The original's code: the MIT licence (`LICENSE-MIT`).
