import Foundation

/// ecom 사이트의 공개 묶음을 읽는다. 로그인이 없고, 앱에서 쓰는 일도 없다.
public final class EcomAPI: Sendable {
    public static let site = URL(string: "https://ecom-terminal.pages.dev")!
    private let http: HTTP

    public init() {
        // 묶음은 5분마다 바뀐다. 서버에 바뀌었는지 물어보고(ETag) 같으면 받아 둔 것을 쓴다.
        let c = URLSessionConfiguration.default
        c.requestCachePolicy = .reloadRevalidatingCacheData
        http = HTTP(base: Self.site, session: URLSession(configuration: c))
    }

    public static func demo() -> EcomAPI {
        let a = EcomAPI()
        a.http.demo = { _, path in
            Fixture.data(path == "events/latest.json" ? "events" : path.replacingOccurrences(of: "bundles/", with: "").replacingOccurrences(of: ".json", with: ""))
        }
        return a
    }

    public func home() async throws -> Home { try await http.get("bundles/home.json") }
    public func domestic() async throws -> Domestic { try await http.get("bundles/market-domestic.json") }
    public func global() async throws -> Global { try await http.get("bundles/market-global.json") }
    public func news() async throws -> News { try await http.get("bundles/news.json") }
    public func stocks() async throws -> StockList { try await http.get("bundles/stocks-kr.json") }
    /// 경보와 주의만, 새것부터
    public func alerts() async throws -> [Alert] {
        try await http.get("events/latest.json", as: [Alert].self)
            .filter { $0.level == "alarm" || $0.level == "alert" }
            .sorted { $0.ts > $1.ts }
    }
    /// 알림의 화면 주소("#/i/kospi")를 사이트 주소로. 사이트 안 주소만 만든다.
    public static func page(_ route: String?) -> URL? {
        guard let route, route.hasPrefix("#/") else { return nil }
        return URL(string: site.absoluteString + "/" + route)
    }
}
