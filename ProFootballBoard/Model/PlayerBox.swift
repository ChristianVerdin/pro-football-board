import Foundation

/// One player line in a box-score category. `stats` always has one entry per label of its category.
struct PlayerBoxRow: Equatable, Sendable, Decodable, Identifiable {
    var id: String
    var name: String
    var number: String
    var position: String
    var stats: [String]

    private enum CodingKeys: String, CodingKey { case id, name, no, pos, stats }

    init(id: String = "", name: String, number: String = "", position: String = "", stats: [String]) {
        self.id = id; self.name = name; self.number = number; self.position = position; self.stats = stats
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        guard let name = c.str(.name), !name.isEmpty else { throw DecodingError.dataCorruptedError(forKey: .name, in: c, debugDescription: "player name") }
        self.name = name
        id = c.str(.id) ?? ""; number = c.str(.no) ?? ""; position = c.str(.pos) ?? ""
        stats = PlayerBoxCategory.cells(c, .stats)
    }
}

struct PlayerBoxCategory: Equatable, Sendable, Decodable, Identifiable {
    static let order = ["passing", "rushing", "receiving", "fumbles", "defensive", "interceptions",
                        "kickReturns", "puntReturns", "kicking", "punting"]
    static let maxLabels = 14
    static let maxRows = 60

    var key: String
    var title: String
    var labels: [String]
    var long: [String]
    var rows: [PlayerBoxRow]
    var totals: [String]
    var id: String { key }

    private enum CodingKeys: String, CodingKey { case key, title, labels, long, rows, totals }

    init(key: String, title: String = "", labels: [String], long: [String] = [], rows: [PlayerBoxRow], totals: [String] = []) {
        let n = min(labels.count, Self.maxLabels)
        self.key = key
        self.title = title.isEmpty ? Self.words(key) : title
        self.labels = Array(labels.prefix(n))
        self.long = Self.fit(long, n)
        self.rows = rows.prefix(Self.maxRows).map { r in var r = r; r.stats = Self.fit(r.stats, n); return r }
        self.totals = totals.isEmpty ? [] : Self.fit(totals, n)
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        guard let key = c.str(.key), !key.isEmpty else { throw DecodingError.dataCorruptedError(forKey: .key, in: c, debugDescription: "category key") }
        self.init(key: key, title: c.str(.title) ?? "", labels: Self.cells(c, .labels), long: Self.cells(c, .long),
                  rows: c.list(.rows), totals: Self.cells(c, .totals))
    }

    /// Strings in order; a non-string element becomes "" so columns stay aligned.
    static func cells<K: CodingKey>(_ c: KeyedDecodingContainer<K>, _ key: K) -> [String] {
        guard let raw = (try? c.decodeIfPresent([Lossy<Cell>].self, forKey: key)) ?? nil else { return [] }
        return raw.map { $0.value?.text ?? "" }
    }

    private struct Cell: Decodable {
        let text: String
        init(from decoder: Decoder) throws {
            let s = try decoder.singleValueContainer()
            if let v = try? s.decode(String.self) { text = v }
            else if let v = try? s.decode(Int.self) { text = String(v) }
            else if let v = try? s.decode(Double.self), v.isFinite { text = String(v) }
            else { throw DecodingError.dataCorruptedError(in: s, debugDescription: "cell") }
        }
    }

    private static func fit(_ list: [String], _ n: Int) -> [String] {
        list.count >= n ? Array(list.prefix(n)) : list + Array(repeating: "", count: n - list.count)
    }

    private static func words(_ key: String) -> String {
        var out = ""
        for ch in key {
            if ch.isUppercase, !out.isEmpty { out.append(" ") }
            out.append(out.isEmpty ? Character(ch.uppercased()) : ch)
        }
        return out
    }

    var rank: Int { Self.order.firstIndex(of: key) ?? Self.order.count }

    func accessibilityLabel(for row: PlayerBoxRow) -> String {
        let stats = zip(labels, row.stats).filter { !$0.1.isEmpty }.map { "\($0) \($1)" }
        return ([row.name] + stats).joined(separator: ", ")
    }
}

enum PlayerSide: String, CaseIterable, Sendable { case both, away, home }

struct PlayerBox: Equatable, Sendable, Decodable {
    var away: [PlayerBoxCategory]
    var home: [PlayerBoxCategory]

    private enum CodingKeys: String, CodingKey { case away, home }

    init(away: [PlayerBoxCategory] = [], home: [PlayerBoxCategory] = []) {
        self.away = Self.ordered(away); self.home = Self.ordered(home)
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.init(away: c.list(.away), home: c.list(.home))
    }

    /// Known categories in the contract's order, unknown ones after them in their given order; empty ones dropped.
    static func ordered(_ list: [PlayerBoxCategory]) -> [PlayerBoxCategory] {
        list.filter { !$0.rows.isEmpty && !$0.labels.isEmpty }
            .enumerated().sorted { ($0.element.rank, $0.offset) < ($1.element.rank, $1.offset) }.map(\.element)
    }

    var ready: Bool { !away.isEmpty || !home.isEmpty }

    /// Which teams to show, away first: both, or just one.
    func groups(_ side: PlayerSide) -> [(side: PlayerSide, categories: [PlayerBoxCategory])] {
        var out: [(PlayerSide, [PlayerBoxCategory])] = []
        if side != .home, !away.isEmpty { out.append((.away, away)) }
        if side != .away, !home.isEmpty { out.append((.home, home)) }
        return out
    }
}
