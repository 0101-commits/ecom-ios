import XCTest
@testable import EcomNativeCore

final class CoreTests: XCTestCase {
    func testFixturesDecode() async throws {
        let api = EcomAPI.demo()
        let home = try await api.home()
        XCTAssertTrue(home.strip.contains { $0.id == "kospi" && $0.value != nil })
        XCTAssertFalse(home.kospiChart?.m3?.isEmpty ?? true)
        let d = try await api.domestic()
        XCTAssertFalse(d.views.amount?.items?.isEmpty ?? true)
        let g = try await api.global()
        XCTAssertFalse(g.views.indices?.first?.points.isEmpty ?? true)
        let n = try await api.news()
        XCTAssertFalse(n.topics.isEmpty)
        let a = try await api.alerts()
        XCTAssertEqual(a.map(\.ts), a.map(\.ts).sorted(by: >))
    }

    func testStockSearch() async throws {
        let l = try await EcomAPI.demo().stocks()
        XCTAssertEqual(l.search("삼성 전자").first?.code, "005930")
        XCTAssertEqual(l.search("000660").first?.code, "000660")
        XCTAssertTrue(l.search(" ").isEmpty)
    }

    func testFormat() {
        let now = Fmt.time("2026-12-24T16:00:00+09:00")!
        XCTAssertEqual(Fmt.asOf("2026-12-24T15:35:46.501890+09:00", now: now), "15:35")
        XCTAssertEqual(Fmt.asOf("2026-12-23", now: now), "12월 23일")
        XCTAssertEqual(Fmt.pct(-0.45), "▼0.45%")
        XCTAssertEqual(Fmt.won(3_303_412_195_000), "3.3조원")
    }

    func testOnlySafeLinks() {
        XCTAssertNil(Headline(title: "", url: "javascript:alert(1)").link)
        XCTAssertNil(EcomAPI.page("https://evil.example"))
        XCTAssertEqual(EcomAPI.page("#/i/kospi")?.absoluteString, "https://ecom-terminal.pages.dev/#/i/kospi")
    }
}
