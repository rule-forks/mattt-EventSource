struct Stream {
    var lines: [(text: [UInt8], end: [UInt8])]

    var bytes: [UInt8] { lines.flatMap { $0.text + $0.end } }

    init(_ bytes: [UInt8]) {
        lines = []
        var text: [UInt8] = []
        var index = 0
        while index < bytes.count {
            let byte = bytes[index]
            index += 1
            guard byte == 0x0A || byte == 0x0D else {
                text.append(byte)
                continue
            }
            var end = [byte]
            if byte == 0x0D, index < bytes.count, bytes[index] == 0x0A {
                end.append(0x0A)
                index += 1
            }
            lines.append((text, end))
            text = []
        }
        if !text.isEmpty { lines.append((text, [])) }
    }

    init(_ random: inout Random) {
        var bytes: [UInt8] = random.chance(8) ? Self.mark : []
        let ends: [[UInt8]] = random.pick([[[0x0A]], [[0x0A]], [[0x0D]], [[0x0D, 0x0A]], [[0x0A], [0x0D], [0x0D, 0x0A]]])
        for _ in 0..<random.number(0...5) {
            for _ in 0..<random.pick([0, 1, 1, 2, 3]) { bytes += Self.line(&random) + random.pick(ends) }
            if !random.chance(3) { bytes += Array("data: \(random.number(0...99))".utf8) + random.pick(ends) }
            for _ in 0..<random.pick([0, 0, 1, 2]) { bytes += Self.line(&random) + random.pick(ends) }
            if !random.chance(3) { bytes += random.pick(ends) }
        }
        if !random.chance(3) { bytes += [0x0A, 0x0A] }
        if random.chance(6) { Self.damage(&bytes, &random) }
        self.init(bytes)
    }

    static let mark: [UInt8] = [0xEF, 0xBB, 0xBF]

    static let joiners = ["\u{301}", "\u{200D}", "\u{FE0F}"].map { Array($0.utf8) }

    static func line(_ random: inout Random) -> [UInt8] {
        let name = random.pick(["data", "data", "data", "data", "id", "id", "event", "event", "retry", "", "Data", "datas", " data", "comment"] + (random.chance(3) ? ["\u{FEFF}data"] : []))
        let colon = random.pick([": ", ": ", ": ", ":", ":  ", ":\t", "", " :"])
        let value =
            switch name {
            case "retry" where random.chance(12): random.pick(["0", "00", "+5", "9223372036854775808", "18446744073709551615"])
            case "retry": random.pick(["1", "5", "20", "007", "-5", "1.5", "5 ", "x", "", "-0", "9223372036854775807", "18446744073709551616"])
            case "id": random.pick(["1", "2", "a b", "é", "", "x\0y", "日本", " 7"])
            case "event": random.pick(["message", "update", "error", "", "é", "a:b"])
            default: random.pick(["a", "two words", "{\"a\": [1, 2]}", "", " led", "a:b", "é日本😀", "\0", "x\u{FEFF}y", "\u{2028}", "[DONE]"])
            }
        let long = random.chance(3) ? String(repeating: "long ", count: random.number(20...2000)) : ""
        let joiner = random.chance(1) ? random.pick(["\u{301}", "\u{200D}", "\0\u{FE0F}"]) : ""
        return Array((name + colon + joiner + long + value).utf8)
    }

    static func damage(_ bytes: inout [UInt8], _ random: inout Random) {
        let place = random.number(0...bytes.count)
        switch random.number(0...3) {
        case 0:
            let pieces = ["\n", "\r", "\r\n", ":", " ", "\0", "\u{FEFF}", "\u{301}", "\u{200D}", "data", "id: 9\n", "\n\n"].map { Array($0.utf8) }
            bytes.insert(contentsOf: random.pick(pieces + [[0xFF], [0xC3], [0xE2, 0x80], [0xEF, 0xBB], [0xF0, 0x9F]]), at: place)

        case 1: bytes.removeSubrange(place..<min(bytes.count, place + random.number(1...3)))

        case 2: bytes.removeSubrange(place...)

        default:
            let moved = Array(bytes[place..<min(bytes.count, place + random.number(1...12))])
            bytes.insert(contentsOf: moved, at: random.number(0...bytes.count))
        }
    }
}

extension Stream {
    func closed() -> Stream { Stream(bytes + [0x0A, 0x0A]) }

    func unmarked() -> Stream {
        var stream = self
        for index in lines.indices.dropFirst() where lines[index].text.starts(with: Self.mark) { stream.lines[index].text.removeFirst(3) }
        return stream
    }

    func retimed(_ strange: ([UInt8]) -> Bool) -> Stream {
        var stream = self
        for (index, line) in lines.enumerated() {
            let start = index == 0 && line.text.starts(with: Self.mark) ? 3 : 0
            guard let colon = line.text.firstIndex(of: 0x3A), line.text[start..<colon].elementsEqual("retry".utf8) else { continue }
            var value = Array(line.text[(colon + 1)...])
            if value.first == 0x20 { value.removeFirst() }
            if !value.isEmpty, value.dropFirst().allSatisfy({ 0x30...0x39 ~= $0 }), strange(value) {
                stream.lines[index].text = line.text[..<colon] + Array(": x".utf8)
            }
        }
        return stream
    }

    func separated() -> Stream {
        var bytes: [UInt8] = []
        var rest = self.bytes[...]
        while let byte = rest.popFirst() {
            bytes.append(byte)
            guard [0x3A, 0x20, 0x00].contains(byte) else { continue }
            while let joiner = Self.joiners.first(where: { rest.starts(with: $0) }) { rest = rest.dropFirst(joiner.count) }
        }
        return Stream(bytes)
    }
}
