import Foundation

/// 받아 오기 · 저장. 읽는 규칙은 MarketModel.swift(HomeBundle · Labels · Refresh).
enum MarketFeed {
    static let base = URL(string: "https://ecom-terminal.pages.dev/")!
    // v2 = 홈 묶음(칸마다 기준일 · 상태 · 장 시각). v1(data.json) 저장본은 읽지 않는다.
    private static let cacheKey = "ecom.snapshot.v2"

    /// 받아 오기 → 저장. 실패하면 마지막 값(낡음 표시)을, 그것도 없으면 nil.
    static func load() async -> MarketSnapshot? {
        do {
            let snap = try await fetch()
            save(snap)
            return snap
        } catch {
            guard var old = cached() else { return nil }
            old.stale = true
            return old
        }
    }

    /// 화면과 같은 홈 묶음(HomeBundle.path)을 받는다.
    /// 칸마다 값 · 등락률 · 기준 시각(asOf) · 상태(state)와 국내 · 미국 장 시각(market)이 들어 있다.
    static func fetch() async throws -> MarketSnapshot {
        async let homeJSON = getJSON(HomeBundle.path)
        async let eventsJSON = getJSON(HomeBundle.eventsPath)

        let homeAny = try await homeJSON
        guard let home = HomeBundle.parse(homeAny) else {
            throw URLError(.cannotParseResponse)
        }
        // 신호 목록은 못 받아도 시세는 보여 준다.
        let events = (try? await eventsJSON) as? [[String: Any]]
        let signal = events.map { HomeBundle.summarize($0) }
        return MarketSnapshot(quotes: home.quotes, signal: signal, market: home.market,
                              fetchedAt: Date(), stale: false)
    }

    // MARK: - 도우미

    private static func getJSON(_ path: String) async throws -> Any {
        var req = URLRequest(url: URL(string: path, relativeTo: base)!)
        req.cachePolicy = .reloadIgnoringLocalCacheData
        req.timeoutInterval = 15
        let (body, resp) = try await URLSession.shared.data(for: req)
        guard let http = resp as? HTTPURLResponse, http.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }
        return try JSONSerialization.jsonObject(with: body)
    }

    private static func save(_ snap: MarketSnapshot) {
        if let data = try? JSONEncoder().encode(snap) {
            UserDefaults.standard.set(data, forKey: cacheKey)
            UserDefaults.standard.removeObject(forKey: "ecom.snapshot.v1")
        }
    }

    private static func cached() -> MarketSnapshot? {
        guard let data = UserDefaults.standard.data(forKey: cacheKey) else { return nil }
        return try? JSONDecoder().decode(MarketSnapshot.self, from: data)
    }
}
