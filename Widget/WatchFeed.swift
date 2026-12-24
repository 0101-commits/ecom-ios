import Foundation

/// 관심 위젯 한 줄.
struct WatchQuote: Codable, Hashable, Identifiable {
    let code: String
    let name: String
    let price: Double?
    let change: Double?
    let kr: Bool
    var id: String { code }
}

/// 관심 위젯 한 판. empty = 보여 줄 종목이 없을 때 안내 글.
struct WatchBoard: Codable, Hashable {
    let title: String
    let quotes: [WatchQuote]
    let fetchedAt: Date
    var stale: Bool
    let empty: String?

    /// 미리보기 · 자리 표시 — 공개 대형주 예시(사용자 관심 목록과 무관).
    static let sample = WatchBoard(
        title: "관심",
        quotes: [
            WatchQuote(code: "005930", name: "삼성전자", price: 200500, change: 2.55, kr: true),
            WatchQuote(code: "000660", name: "SK하이닉스", price: 612000, change: 3.56, kr: true),
            WatchQuote(code: "AAPL", name: "Apple", price: 350.95, change: -0.42, kr: false),
            WatchQuote(code: "035420", name: "NAVER", price: 251000, change: 0.80, kr: true),
            WatchQuote(code: "MSFT", name: "Microsoft", price: 512.3, change: 1.1, kr: false),
            WatchQuote(code: "005380", name: "현대차", price: 238000, change: -1.24, kr: true),
        ],
        fetchedAt: Date(), stale: false, empty: nil)
}

enum WatchFeed {
    /// ecom 시세 중계(Worker GET 프록시 — 사이트와 같은 길). Origin 이 없는 요청도 받는다(레이트리밋으로 방어).
    static let proxy = "https://ecom-dashboard-proxy.e-hcg.workers.dev/?url="
    private static let namesKey = "ecom.stocksKr.v1"
    private static let boardKey = "ecom.watchBoard.v1"
    static let maxCount = 10

    /// 무엇을 보일지: 설정의 종목 코드 > 설정의 그룹 이름 > 앱이 넘긴 관심 목록 전체.
    static func pick(codes: String?, group: String?) -> (title: String, ids: [String], empty: String?) {
        let typed = (codes ?? "")
            .split(whereSeparator: { $0 == "," || $0 == " " || $0 == "\n" })
            .map { $0.trimmingCharacters(in: .whitespaces).uppercased() }
            .filter { WatchShare.isStock($0) }
        if !typed.isEmpty { return ("관심", unique(typed), nil) }
        guard let shared = WatchShare.load() else {
            return ("관심", [], "위젯을 길게 눌러 「위젯 편집」에서 종목 코드를 넣으세요. 앱을 한 번 열면 앱의 관심 종목을 보여 줍니다.")
        }
        let g = (group ?? "").trimmingCharacters(in: .whitespaces)
        if !g.isEmpty {
            guard let found = shared.groups.first(where: { $0.name == g }) else {
                return (g, [], "앱에 「\(g)」 관심 그룹이 없습니다. 「위젯 편집」에서 관심 그룹 이름을 확인하세요.")
            }
            let ids = unique(found.ids.filter(WatchShare.isStock))
            return (g, ids, ids.isEmpty ? "이 관심 그룹에 종목이 없습니다." : nil)
        }
        let ids = unique(shared.watch.filter(WatchShare.isStock))
        return ("관심", ids, ids.isEmpty ? "앱에서 관심 종목을 담으면 여기에 보입니다." : nil)
    }

    /// 받아 오기 → 저장. 다 실패하면 마지막 판(낡음 표시).
    static func load(codes: String?, group: String?, limit: Int) async -> WatchBoard {
        let p = pick(codes: codes, group: group)
        let ids = Array(p.ids.prefix(min(limit, maxCount)))
        if ids.isEmpty { return WatchBoard(title: p.title, quotes: [], fetchedAt: Date(), stale: false, empty: p.empty) }
        let names = await stockNames()
        let quotes = await withTaskGroup(of: (Int, WatchQuote).self) { tg -> [WatchQuote] in
            for (i, id) in ids.enumerated() {
                tg.addTask { (i, await quote(id, names: names)) }
            }
            var out: [(Int, WatchQuote)] = []
            for await r in tg { out.append(r) }
            return out.sorted { $0.0 < $1.0 }.map { $0.1 }
        }
        let cacheKey = boardKey + "|" + ids.joined(separator: ",")
        if quotes.allSatisfy({ $0.price == nil }), let old = cached(cacheKey) {
            var b = old
            b.stale = true
            return b
        }
        let board = WatchBoard(title: p.title, quotes: quotes, fetchedAt: Date(), stale: false, empty: nil)
        save(board, cacheKey)
        return board
    }

    // MARK: - 국내 종목 이름 · 시장(사이트 공개 묶음 stocks-kr.json — 하루 한 번)

    struct KrName: Codable { let name: String; let kosdaq: Bool }

    static func stockNames() async -> [String: KrName] {
        struct Cache: Codable { let at: Date; let map: [String: KrName] }
        let d = UserDefaults.standard
        if let data = d.data(forKey: namesKey), let c = try? JSONDecoder().decode(Cache.self, from: data),
           Date().timeIntervalSince(c.at) < 20 * 3600 {
            return c.map
        }
        var req = URLRequest(url: URL(string: "bundles/stocks-kr.json", relativeTo: MarketFeed.base)!)
        req.timeoutInterval = 15
        guard let (body, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let j = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
              let rows = j["rows"] as? [[Any]]
        else {
            if let data = d.data(forKey: namesKey), let c = try? JSONDecoder().decode(Cache.self, from: data) { return c.map }
            return [:]
        }
        let markets = (j["markets"] as? [String]) ?? []
        var map: [String: KrName] = [:]
        for r in rows where r.count >= 3 {
            guard let code = r[0] as? String, let name = r[1] as? String else { continue }
            let mi = (r[2] as? NSNumber)?.intValue ?? 0
            map[code] = KrName(name: name, kosdaq: mi < markets.count && markets[mi] == "코스닥")
        }
        if let data = try? JSONEncoder().encode(Cache(at: Date(), map: map)) { d.set(data, forKey: namesKey) }
        return map
    }

    // MARK: - 한 종목 시세(Yahoo 일봉 — 사이트 quotes.ts parseChart 와 같은 규칙)

    static func quote(_ id: String, names: [String: KrName]) async -> WatchQuote {
        let kr = WatchShare.isKR(id)
        if kr {
            let known = names[id]
            // 시장을 알면 그 접미사만, 모르면(ETF 등) 코스피 → 코스닥 차례. 거래소 표식이 맞는 응답만 받는다.
            let tries: [(String, String)] = known.map { [$0.kosdaq ? (".KQ", "KOE") : (".KS", "KSC")] }
                ?? [(".KS", "KSC"), (".KQ", "KOE")]
            for (sfx, ex) in tries {
                if let r = await chart(id + sfx, exchange: ex) {
                    return WatchQuote(code: id, name: known?.name ?? r.name ?? id, price: r.price, change: r.change, kr: true)
                }
            }
            return WatchQuote(code: id, name: known?.name ?? id, price: nil, change: nil, kr: true)
        }
        let r = await chart(id, exchange: nil)
        return WatchQuote(code: id, name: r?.name ?? id, price: r?.price, change: r?.change, kr: false)
    }

    private static func chart(_ sym: String, exchange: String?) async -> (price: Double, change: Double?, name: String?)? {
        let yahoo = "https://query1.finance.yahoo.com/v8/finance/chart/\(sym)?range=5d&interval=1d"
        guard let enc = yahoo.addingPercentEncoding(withAllowedCharacters: .alphanumerics),
              let url = URL(string: proxy + enc) else { return nil }
        var req = URLRequest(url: url)
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.timeoutInterval = 15
        guard let (body, resp) = try? await URLSession.shared.data(for: req),
              (resp as? HTTPURLResponse)?.statusCode == 200,
              let j = try? JSONSerialization.jsonObject(with: body) as? [String: Any],
              let res = ((j["chart"] as? [String: Any])?["result"] as? [[String: Any]])?.first,
              let meta = res["meta"] as? [String: Any]
        else { return nil }
        if let exchange, (meta["exchangeName"] as? String) != exchange || (meta["instrumentType"] as? String) == "MUTUALFUND" {
            return nil
        }
        let closes = ((((res["indicators"] as? [String: Any])?["quote"] as? [[String: Any]])?.first)?["close"] as? [Any]) ?? []
        let stamps = (res["timestamp"] as? [Any]) ?? []
        let off = (meta["gmtoffset"] as? NSNumber)?.doubleValue ?? 0
        func pos(_ a: Any?) -> Double? { (a as? NSNumber).map(\.doubleValue).flatMap { $0 > 0 ? $0 : nil } }
        func day(_ i: Int) -> Int? { i < stamps.count ? (stamps[i] as? NSNumber).map { Int(($0.doubleValue + off) / 86400) } : nil }
        guard let price = pos(meta["regularMarketPrice"]) ?? pos(closes.last) else { return nil }
        // 전일 종가 = 마지막 일봉과 다른 날짜인 일봉 중 가장 최근의 종가(장중 같은 날 일봉 둘 · 빈 종가 건너뜀)
        var prev: Double?
        let last = day(closes.count - 1)
        var i = closes.count - 2
        while i >= 0 && prev == nil {
            if last == nil || day(i) != last { prev = pos(closes[i]) }
            i -= 1
        }
        prev = prev ?? pos(meta["chartPreviousClose"]) ?? pos(meta["previousClose"])
        let name = (meta["shortName"] as? String) ?? (meta["longName"] as? String)
        return (price, prev.map { (price / $0 - 1) * 100 }, name)
    }

    // MARK: - 도우미

    private static func unique(_ ids: [String]) -> [String] {
        var seen = Set<String>()
        return ids.filter { seen.insert($0).inserted }
    }

    private static func save(_ b: WatchBoard, _ key: String) {
        if let data = try? JSONEncoder().encode(b) { UserDefaults.standard.set(data, forKey: key) }
    }

    private static func cached(_ key: String) -> WatchBoard? {
        guard let data = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WatchBoard.self, from: data)
    }
}
