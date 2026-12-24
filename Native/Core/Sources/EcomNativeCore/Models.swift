import Foundation

// 사이트가 5분마다 새로 올리는 묶음(economic-site 의 bundles/*.json). 만드는 곳은 economic-site 의 scripts/build_bundles.py 다.
// 원천이 빠진 칸은 null 로 오므로 값은 거의 다 선택형으로 둔다.

/// 지수, 환율, 금리 같은 시세 한 칸
public struct Quote: Codable, Identifiable, Hashable, Sendable {
    public var id: String
    public var label: String?
    public var short: String?
    public var unit: String?
    public var decimals: Int?
    public var value: Double?
    public var change: Double?
    public var changePct: Double?
    public var asOf: String?
    /// live 실시간, prev 마지막 장, stale 늦음, kept 직전 값, missing 없음
    public var state: String?
    public var spark: [Double?]?
    public var series: [DayValue]?
    public var reasonShort: String?

    public var name: String { short ?? label ?? id }
    public var points: [Double] { series?.map(\.value) ?? spark?.compactMap { $0 } ?? [] }
}

/// ["2026-12-24", 5246.43]
public struct DayValue: Codable, Hashable, Identifiable, Sendable {
    public var day: String
    public var value: Double
    public var id: String { day }
    public init(day: String, value: Double) { self.day = day; self.value = value }
    public init(from d: Decoder) throws {
        var c = try d.unkeyedContainer()
        day = try c.decode(String.self)
        value = try c.decode(Double.self)
    }
    public func encode(to e: Encoder) throws {
        var c = e.unkeyedContainer()
        try c.encode(day)
        try c.encode(value)
    }
    public var date: Date? { Fmt.day(day) }
}

public struct Market: Codable, Hashable, Sendable {
    public var state: String?
    public var label: String?
    public var today: String?
    public var session: String?
}

public struct Stock: Codable, Hashable, Identifiable, Sendable {
    public var name: String
    public var code: String
    public var market: String?
    public var price: Double?
    public var chgPct: Double?
    public var amount: Double?
    public var id: String { code }
}

public struct Headline: Codable, Hashable, Identifiable, Sendable {
    public var title: String
    public var source: String?
    public var url: String
    public var at: String?
    public var id: String { url }
    public init(title: String, source: String? = nil, url: String, at: String? = nil) { self.title = title; self.source = source; self.url = url; self.at = at }
    /// 기사 주소는 바깥에서 온 값이다. 웹 주소만 연다.
    public var link: URL? { URL(string: url).flatMap { ["https", "http"].contains($0.scheme?.lowercased() ?? "") ? $0 : nil } }
}

public struct Home: Codable, Sendable {
    public struct Chart: Codable, Sendable {
        public var w1: [DayValue]?
        public var m3: [DayValue]?
        enum CodingKeys: String, CodingKey { case w1 = "1w", m3 = "3m" }
    }
    public struct Investors: Codable, Sendable {
        public struct Day: Codable, Hashable, Sendable { public var date: String?; public var foreign: Double?; public var inst: Double?; public var retail: Double? }
        public var unit: String?
        public var asOf: String?
        public var today: Day?
    }
    public struct Brief: Codable, Sendable { public var asOf: String?; public var lines: [String]? }
    public struct Event: Codable, Hashable, Identifiable, Sendable {
        public var date: String
        public var time: String?
        public var name: String
        public var id: String { date + name }
    }
    public var asOf: String?
    public var market: Market?
    public var strip: [Quote]
    public var kospiChart: Chart?
    public var investors: Investors?
    public var brief: Brief?
    public var schedule: [Event]?
}

public struct Domestic: Codable, Sendable {
    public struct Ranking: Codable, Sendable { public var asOf: String?; public var items: [Stock]? }
    public struct Split: Codable, Sendable { public var asOf: String?; public var kospi: [Stock]?; public var kosdaq: [Stock]? }
    public struct Views: Codable, Sendable { public var amount: Ranking?; public var gainers: Split?; public var losers: Split? }
    public var strip: [Quote]
    public var views: Views
}

public struct Global: Codable, Sendable {
    public struct Views: Codable, Sendable { public var indices: [Quote]? }
    public var strip: [Quote]
    public var views: Views
}

public struct News: Codable, Sendable {
    public var asOf: String?
    public var topics: [String: [Headline]]
}

/// 국내 상장 종목 목록. 한 줄 = [코드, 이름, 시장 번호, 업종 번호]
public struct StockList: Codable, Sendable {
    public struct Row: Codable, Hashable, Sendable {
        public var code: String
        public var name: String
        public var market: Int?
        public var sector: Int?
        public init(from d: Decoder) throws {
            var c = try d.unkeyedContainer()
            code = try c.decode(String.self)
            name = try c.decode(String.self)
            market = try c.decodeIfPresent(Int.self)
            sector = try c.decodeIfPresent(Int.self)
        }
        public func encode(to e: Encoder) throws {
            var c = e.unkeyedContainer()
            try c.encode(code); try c.encode(name); try c.encode(market); try c.encode(sector)
        }
    }
    public var markets: [String]
    public var sectors: [String]
    public var rows: [Row]

    public func detail(_ r: Row) -> String {
        [r.market.flatMap { markets.indices.contains($0) ? markets[$0] : nil }, r.sector.flatMap { sectors.indices.contains($0) ? sectors[$0] : nil }]
            .compactMap { $0 }.joined(separator: ", ")
    }
    /// 이름 앞이 맞는 것부터, 그다음 이름 가운데와 코드. 띄어쓰기와 대소문자는 가리지 않는다.
    public func search(_ q: String, limit: Int = 50) -> [Row] {
        let k = q.lowercased().filter { !$0.isWhitespace }
        guard !k.isEmpty else { return [] }
        var head: [Row] = [], rest: [Row] = []
        for r in rows {
            let n = r.name.lowercased().filter { !$0.isWhitespace }
            if n.hasPrefix(k) || r.code.lowercased() == k { head.append(r) } else if n.contains(k) || r.code.lowercased().hasPrefix(k) { rest.append(r) }
        }
        return Array((head + rest).prefix(limit))
    }
}

public struct Alert: Codable, Identifiable, Hashable, Sendable {
    public var key: String
    /// alarm 경보, alert 주의, 그 밖(record, brief, notice)은 앱에 보이지 않는다
    public var level: String
    public var title: String
    public var why: String?
    public var next: String?
    public var url: String?
    public var ts: String
    public var id: String { key + ts }
}

public enum Fmt {
    private static let seoul = TimeZone(identifier: "Asia/Seoul")!
    private static func f(_ p: String) -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "ko_KR")
        f.calendar = Calendar(identifier: .gregorian)
        f.timeZone = seoul
        f.dateFormat = p
        return f
    }
    public static func day(_ s: String) -> Date? { f("yyyy-MM-dd").date(from: String(s.prefix(10))) }
    public static func time(_ s: String) -> Date? {
        // 소수점 아래 자릿수가 들쭉날쭉해 떼고 읽는다
        ISO8601DateFormatter().date(from: s.replacingOccurrences(of: #"\.\d+"#, with: "", options: .regularExpression))
    }
    /// 값이 언제 것인지. 오늘 시각이면 「15:35」, 아니면 「12월 23일」
    public static func asOf(_ s: String?, now: Date = Date()) -> String {
        guard let s else { return "" }
        if s.count > 10, let t = time(s), f("yyyy-MM-dd").string(from: t) == f("yyyy-MM-dd").string(from: now) { return f("HH:mm").string(from: t) }
        return (s.count > 10 ? time(s) : day(s)).map { f("M월 d일").string(from: $0) } ?? ""
    }
    public static func number(_ v: Double?, _ digits: Int = 2) -> String {
        guard let v else { return "–" }
        return v.formatted(.number.precision(.fractionLength(digits)).grouping(.automatic).locale(Locale(identifier: "ko_KR")))
    }
    public static func pct(_ v: Double?) -> String {
        guard let v else { return "" }
        return (v > 0 ? "▲" : v < 0 ? "▼" : "") + number(abs(v), 2) + "%"
    }
    /// 원 단위 금액을 조, 억으로
    public static func won(_ v: Double?) -> String {
        guard let v else { return "" }
        return abs(v) >= 1e12 ? number(v / 1e12, 1) + "조원" : number(v / 1e8, 0) + "억원"
    }
}
