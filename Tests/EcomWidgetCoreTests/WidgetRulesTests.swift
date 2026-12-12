import Foundation
import XCTest
@testable import EcomWidgetCore

/// 위젯 규칙 시험 — 휴장일 종가가 오늘 시세처럼 보이지 않게(es-edge-09), 작은 묶음만 받게(es-edge-10).
final class WidgetRulesTests: XCTestCase {

    // 2026-12-12(토) 20:07 라이브 bundles/home.json 에서 위젯이 쓰는 칸만 옮겼다.
    // 같은 때 data.json lastUpdated 는 20:07:41 — 옛 위젯은 머리 줄에 「20:07」을 적고 금요일 종가를 보였다.
    static let saturdayHome = #"""
    {
      "asOf": "2026-12-12T20:07:41.351327+09:00",
      "market": {"state": "holiday", "label": "휴장", "today": "2026-12-12", "session": null, "nextOpen": null,
                 "calendarKnown": false, "openAt": null, "closeAt": null,
                 "us": {"state": "holiday", "label": "휴장", "session": "2026-12-11",
                        "openAt": "2026-12-14T23:30:00+09:00", "closeAt": "2026-12-15T06:00:00+09:00",
                        "nextOpen": "2026-12-14T23:30:00+09:00"}},
      "strip": [
        {"id": "kospi", "value": 5064.32, "change": -286.82, "changePct": -5.36,
         "asOf": "2026-12-11T20:30:07+09:00", "state": "stale"},
        {"id": "kosdaq", "value": 707.88, "change": -25.9, "changePct": -3.53,
         "asOf": "2026-12-11T20:30:07+09:00", "state": "stale"},
        {"id": "sp500", "value": 7066.17, "change": 20.43, "changePct": 0.29, "asOf": "2026-12-11", "state": "stale"},
        {"id": "nasdaq", "value": 23587.96, "change": 247.41, "changePct": 1.06, "asOf": "2026-12-11", "state": "stale"},
        {"id": "usdkrw", "value": 1323.7, "change": -4.38, "changePct": -0.33, "asOf": "2026-12-11", "state": "prev"},
        {"id": "us10y", "value": 4.93, "change": 0.01, "changePct": null, "asOf": "2026-12-10", "state": "prev"}
      ]
    }
    """#

    // MARK: 도우미

    func at(_ iso: String) -> Date { WidgetTime.parseDate(iso)! }

    func snapshot(_ json: String, stale: Bool = false) throws -> MarketSnapshot {
        let any = try JSONSerialization.jsonObject(with: Data(json.utf8))
        let home = try XCTUnwrap(HomeBundle.parse(any))
        return MarketSnapshot(quotes: home.quotes, signal: nil, market: home.market,
                              fetchedAt: at("2026-12-12T20:08:00+09:00"), stale: stale)
    }

    func market(today: String, open: Bool, session: String?, usSession: String,
                usOpen: String, usClose: String, nextOpen: String? = nil) -> MarketState {
        MarketState(kr: MarketSession(state: open ? "open" : "holiday", session: session,
                                      openAt: open ? today + "T09:00:00+09:00" : nil,
                                      closeAt: open ? today + "T15:30:00+09:00" : nil,
                                      nextOpen: nextOpen),
                    today: today,
                    us: MarketSession(state: "closed", session: usSession, openAt: usOpen, closeAt: usClose,
                                      nextOpen: usOpen))
    }

    func quote(_ key: String, asOf: String?, state: String, liveUntil: String? = nil) -> Quote {
        Quote(key: key, name: key, value: 100, change: 1.0, asOf: asOf, state: state, liveUntil: liveUntil)
    }

    // MARK: 묶음 읽기

    func testReadsHomeBundleNotDataJSON() throws {
        XCTAssertEqual(HomeBundle.path, "bundles/home.json")
        // 받는 쪽 코드에 data.json 통째 받기가 되살아나지 않게(1.5MB · 위젯 메모리 한도).
        let feed = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Widget/MarketFeed.swift")
        let source = try String(contentsOf: feed, encoding: .utf8)
        XCTAssertFalse(source.contains("data.json\""), "위젯이 data.json 을 받는다")
        XCTAssertTrue(source.contains("HomeBundle.path"))
    }

    func testParseHomeBundle() throws {
        let snap = try snapshot(Self.saturdayHome)
        XCTAssertEqual(snap.quotes.map(\.key), ["KOSPI", "KOSDAQ", "USDKRW", "SP500", "NASDAQ"])
        let k = try XCTUnwrap(snap.quote("KOSPI"))
        XCTAssertEqual(k.value, 5064.32)
        XCTAssertEqual(k.change, -5.36)          // 등락률은 changePct(화면과 같은 값)
        XCTAssertEqual(k.asOf, "2026-12-11T20:30:07+09:00")
        XCTAssertEqual(k.state, "stale")
        XCTAssertEqual(snap.quote("USDKRW")?.change, -0.33)
        XCTAssertEqual(snap.market?.kr.state, "holiday")
        XCTAssertEqual(snap.market?.today, "2026-12-12")
        XCTAssertEqual(snap.market?.us?.session, "2026-12-11")
    }

    func testParseMissingCellAndBadBundle() throws {
        let one = #"{"strip": [{"id": "kospi", "value": 1.0, "changePct": 0.5, "asOf": "2026-12-11", "state": "prev"}]}"#
        let snap = try snapshot(one)
        XCTAssertNil(snap.quote("NASDAQ")?.value)
        XCTAssertEqual(snap.quote("NASDAQ")?.state, "missing")
        XCTAssertNil(snap.market)
        XCTAssertNil(HomeBundle.parse(["strip": [[String: Any]]()]))      // 값이 하나도 없으면 저장본을 쓴다
        XCTAssertNil(HomeBundle.parse(["lastUpdated": "2026-12-12T20:07:41+09:00"]))   // data.json 모양
        XCTAssertNil(HomeBundle.parse([1, 2]))
    }

    // MARK: 머리 줄 · 꼬리표 — es-edge-09

    func testSaturdayShowsFridayCloseNotFetchTime() throws {
        let snap = try snapshot(Self.saturdayHome)
        let now = at("2026-12-12T20:10:00+09:00")
        let head = Labels.header(snap, now: now)
        XCTAssertEqual(head, "휴장 · 12/11 마감")
        XCTAssertFalse(head.contains("20:07"))
        // 묶음은 주말 12시간이 지나 stale 이라 하지만, 마지막 세션의 종가다 — 「지연」이 아니라 「12/11 마감」.
        XCTAssertEqual(Labels.cellTag(snap.quote("KOSPI"), market: snap.market, now: now),
                       CellTag(text: "12/11 마감", short: "12/11", late: false))
        // 머리 줄이 이미 말했으므로 칸마다 되풀이하지 않는다.
        for key in ["KOSPI", "KOSDAQ", "USDKRW", "SP500", "NASDAQ"] {
            XCTAssertEqual(Labels.visibleTag(snap.quote(key), snap: snap, now: now), .none, key)
        }
        // 잠금 화면(머리 줄 없음)은 줄마다 날짜.
        XCTAssertEqual(Labels.cellTag(snap.quote("NASDAQ"), market: snap.market, now: now).short, "12/11")
    }

    func testSundayStillSaysFridayClose() throws {
        let snap = try snapshot(Self.saturdayHome)       // 일요일엔 토요일 묶음을 들고 있을 수도 있다
        XCTAssertEqual(Labels.header(snap, now: at("2026-12-13T10:00:00+09:00")), "휴장 · 12/11 마감")
    }

    func testFridayFetchRedrawnAtSaturdayMidnight() {
        let m = market(today: "2026-12-11", open: true, session: "2026-12-11", usSession: "2026-12-10",
                       usOpen: "2026-12-11T23:30:00+09:00", usClose: "2026-12-12T06:00:00+09:00")
        let snap = MarketSnapshot(quotes: [quote("KOSPI", asOf: "2026-12-11T15:45:00+09:00", state: "prev")],
                                  signal: nil, market: m, fetchedAt: at("2026-12-11T16:00:00+09:00"), stale: false)
        let evening = at("2026-12-11T16:00:00+09:00")
        XCTAssertEqual(Labels.header(snap, now: evening), "장 마감")
        XCTAssertEqual(Labels.cellTag(snap.quote("KOSPI"), market: m, now: evening), .none)   // 오늘 종가
        // 갱신이 없어도 자정 칸이 다시 그린다 — 금요일 등락이 「오늘」로 읽히지 않는다.
        XCTAssertEqual(Labels.header(snap, now: at("2026-12-12T00:00:00+09:00")), "휴장 · 12/11 마감")
    }

    func testKoreanSessionLive() {
        let m = market(today: "2026-12-15", open: true, session: "2026-12-15", usSession: "2026-12-14",
                       usOpen: "2026-12-15T23:30:00+09:00", usClose: "2026-12-16T06:00:00+09:00")
        let snap = MarketSnapshot(quotes: [
            quote("KOSPI", asOf: "2026-12-15T10:04:30+09:00", state: "live", liveUntil: "2026-12-15T10:19:30+09:00"),
            quote("USDKRW", asOf: "2026-12-15T10:04:00+09:00", state: "live", liveUntil: "2026-12-15T10:19:00+09:00"),
            quote("SP500", asOf: "2026-12-14", state: "prev"),
        ], signal: nil, market: m, fetchedAt: at("2026-12-15T10:05:00+09:00"), stale: false)
        let now = at("2026-12-15T10:05:00+09:00")
        XCTAssertEqual(Labels.header(snap, now: now), "장중 10:04")
        XCTAssertEqual(Labels.visibleTag(snap.quote("KOSPI"), snap: snap, now: now), .none)
        XCTAssertEqual(Labels.visibleTag(snap.quote("USDKRW"), snap: snap, now: now), .none)
        // 미국 지수는 어제(미국 월요일) 종가 — 칸에 날짜가 붙는다.
        XCTAssertEqual(Labels.visibleTag(snap.quote("SP500"), snap: snap, now: now),
                       CellTag(text: "12/14 마감", short: "12/14", late: false))

        // 실시간 기한이 지나 그려지면 「실시간」이 아니라 그 시각 값.
        let later = at("2026-12-15T10:40:00+09:00")
        XCTAssertEqual(Labels.header(snap, now: later), "장중")
        XCTAssertEqual(Labels.cellTag(snap.quote("KOSPI"), market: m, now: later),
                       CellTag(text: "10:04 기준", short: "10:04", late: true, dim: false))
        // 2시간이 넘으면 지금 움직임이 아니다 — 등락 색을 끈다.
        XCTAssertTrue(Labels.cellTag(snap.quote("KOSPI"), market: m, now: at("2026-12-15T12:05:00+09:00")).dim)
    }

    func testBeforeOpenShowsLastClose() {
        let m = market(today: "2026-12-15", open: true, session: "2026-12-14", usSession: "2026-12-14",
                       usOpen: "2026-12-15T23:30:00+09:00", usClose: "2026-12-16T06:00:00+09:00")
        let snap = MarketSnapshot(quotes: [quote("KOSPI", asOf: "2026-12-14T15:45:00+09:00", state: "prev"),
                                           quote("NASDAQ", asOf: "2026-12-14", state: "prev")],
                                  signal: nil, market: m, fetchedAt: at("2026-12-15T08:00:00+09:00"), stale: false)
        let now = at("2026-12-15T08:00:00+09:00")
        XCTAssertEqual(Labels.header(snap, now: now), "개장 전 · 12/14 마감")
        XCTAssertEqual(Labels.visibleTag(snap.quote("NASDAQ"), snap: snap, now: now), .none)
    }

    func testValueOlderThanLastSessionIsLate() {
        let m = market(today: "2026-12-15", open: true, session: "2026-12-15", usSession: "2026-12-14",
                       usOpen: "2026-12-15T23:30:00+09:00", usClose: "2026-12-16T06:00:00+09:00")
        let snap = MarketSnapshot(quotes: [quote("KOSPI", asOf: "2026-12-11T15:45:00+09:00", state: "stale")],
                                  signal: nil, market: m, fetchedAt: at("2026-12-15T10:05:00+09:00"), stale: false)
        let now = at("2026-12-15T10:05:00+09:00")
        XCTAssertEqual(Labels.header(snap, now: now), "장중")
        XCTAssertEqual(Labels.visibleTag(snap.quote("KOSPI"), snap: snap, now: now),
                       CellTag(text: "12/11 기준", short: "12/11", late: true, dim: true))
    }

    func testWeekdayHoliday() {
        // 2026-12-25(금) 성탄절 — 국내 휴장, 미국 12/24 세션.
        let m = MarketState(kr: MarketSession(state: "holiday", session: "2026-12-24", openAt: nil, closeAt: nil,
                                              nextOpen: "2026-12-28T09:00:00+09:00"),
                            today: "2026-12-25",
                            us: MarketSession(state: "holiday", session: "2026-12-24",
                                              openAt: "2026-12-28T23:30:00+09:00", closeAt: "2026-12-29T06:00:00+09:00"))
        let snap = MarketSnapshot(quotes: [quote("KOSPI", asOf: "2026-12-24T15:45:00+09:00", state: "prev"),
                                           quote("SP500", asOf: "2026-12-24", state: "prev")],
                                  signal: nil, market: m, fetchedAt: at("2026-12-25T11:00:00+09:00"), stale: false)
        let now = at("2026-12-25T11:00:00+09:00")
        XCTAssertEqual(Labels.header(snap, now: now), "휴장 · 12/24 마감")
        XCTAssertEqual(Labels.visibleTag(snap.quote("SP500"), snap: snap, now: now), .none)
        XCTAssertEqual(Refresh.nextRefresh(after: now, market: m), at("2026-12-25T14:00:00+09:00"))
    }

    func testKeptAndFetchFailure() throws {
        let kept = quote("USDKRW", asOf: nil, state: "kept")
        XCTAssertEqual(Labels.cellTag(kept, market: nil, now: Date()),
                       CellTag(text: "직전 값", short: "직전", late: true, dim: true))
        let missing = Quote(key: "KOSPI", name: "코스피", value: nil, change: nil, state: "missing")
        XCTAssertEqual(Labels.cellTag(missing, market: nil, now: Date()), .none)
        let snap = try snapshot(Self.saturdayHome, stale: true)
        XCTAssertEqual(Labels.header(snap, now: at("2026-12-12T21:00:00+09:00")), "휴장 · 12/11 마감 · 이전 값")
    }

    // 2026-12-15(화) 00:05 묶음 — 미국 장중(월요일 세션), 국내 개장 전.
    func usNightMarket() -> MarketState {
        MarketState(kr: MarketSession(state: "closed", session: "2026-12-14", openAt: "2026-12-15T09:00:00+09:00",
                                      closeAt: "2026-12-15T15:30:00+09:00", nextOpen: "2026-12-15T09:00:00+09:00"),
                    today: "2026-12-15",
                    us: MarketSession(state: "open", session: "2026-12-14", openAt: "2026-12-14T23:30:00+09:00",
                                      closeAt: "2026-12-15T06:00:00+09:00", nextOpen: "2026-12-15T23:30:00+09:00"))
    }

    func testLiveValueAcrossMidnightIsNotAClose() {
        // 미국 장 · 원·달러 실시간 값의 시각이 한국 자정 앞이어도 지금 값이다 — 「12/14 마감」이 아니다.
        let m = usNightMarket()
        let sp = quote("SP500", asOf: "2026-12-14T23:58:00+09:00", state: "live", liveUntil: "2026-12-15T00:13:00+09:00")
        let fx = quote("USDKRW", asOf: "2026-12-14T23:58:00+09:00", state: "live", liveUntil: "2026-12-15T00:13:00+09:00")
        let now = at("2026-12-15T00:05:00+09:00")
        XCTAssertEqual(Labels.cellTag(sp, market: m, now: now), .none)
        XCTAssertEqual(Labels.cellTag(fx, market: m, now: now), .none)
        // 실시간 기한이 지나면 그 시각 값 — 여전히 「마감」이 아니다.
        let later = at("2026-12-15T00:20:00+09:00")
        XCTAssertEqual(Labels.cellTag(sp, market: m, now: later),
                       CellTag(text: "23:58 기준", short: "23:58", late: true, dim: false))
        XCTAssertEqual(Labels.cellTag(fx, market: m, now: later),
                       CellTag(text: "23:58 기준", short: "23:58", late: true, dim: false))
        // 잠금 화면 줄도 「12/14」(마감처럼 읽힌다)를 달지 않는다.
        XCTAssertNotEqual(Labels.cellTag(sp, market: m, now: now).short, "12/14")
    }

    func testIntradayValueSeenNextDayIsNotAClose() throws {
        // 금요일 14:00 장중 값(15:30 마감 전)이 토요일에 남아 있으면 「12/11 마감」이 아니라 늦은 값이다.
        let sat = try snapshot(Self.saturdayHome).market
        let k = quote("KOSPI", asOf: "2026-12-11T14:00:00+09:00", state: "stale")
        XCTAssertEqual(Labels.cellTag(k, market: sat, now: at("2026-12-12T09:00:00+09:00")),
                       CellTag(text: "12/11 기준", short: "12/11", late: true, dim: true))
        // 12시간 안이면 시각으로(자정 칸).
        XCTAssertEqual(Labels.cellTag(k, market: sat, now: at("2026-12-12T00:00:00+09:00")),
                       CellTag(text: "14:00 기준", short: "14:00", late: true, dim: true))
        // 머리 줄은 그 값을 마감이라 하지 않는다.
        let snap = MarketSnapshot(quotes: [k], signal: nil, market: sat,
                                  fetchedAt: at("2026-12-12T09:00:00+09:00"), stale: false)
        XCTAssertEqual(Labels.header(snap, now: at("2026-12-12T09:00:00+09:00")), "휴장")
        // 15:30 뒤에 확인된 값은 그날 종가다.
        let close = quote("KOSPI", asOf: "2026-12-11T15:45:00+09:00", state: "stale")
        XCTAssertEqual(Labels.cellTag(close, market: sat, now: at("2026-12-12T09:00:00+09:00")),
                       CellTag(text: "12/11 마감", short: "12/11", late: false))
    }

    // MARK: 경보 · 주의

    func testTodaySignalHiddenNextDay() throws {
        let rows: [[String: Any]] = [
            ["level": "alarm", "ts": "2026-12-11T10:01:00+09:00", "title": "코스피 매도 사이드카 발동", "url": "#/a"],
            ["level": "alert", "ts": "2026-12-11T09:30:00+09:00", "title": "코스닥 급락"],
            ["level": "notice", "ts": "2026-12-11T09:00:00+09:00", "title": "안내"],
            ["level": "alarm", "ts": "2026-12-10T10:00:00+09:00", "title": "어제"],
        ]
        let s = HomeBundle.summarize(rows, now: at("2026-12-11T12:00:00+09:00"))
        XCTAssertEqual(s.alarms, 1)
        XCTAssertEqual(s.alerts, 1)
        XCTAssertEqual(s.title, "코스피 매도 사이드카 발동")
        XCTAssertEqual(s.day, "2026-12-11")
        let snap = MarketSnapshot(quotes: [], signal: s, market: nil, fetchedAt: Date(), stale: false)
        XCTAssertNotNil(Labels.todaySignal(snap, now: at("2026-12-11T23:59:00+09:00")))
        XCTAssertNil(Labels.todaySignal(snap, now: at("2026-12-12T00:00:00+09:00")))   // 「오늘 경보 1」이 토요일에 남지 않게
    }

    // MARK: 갱신 시각

    func testRefreshStretchesOnClosedDays() throws {
        let sat = try snapshot(Self.saturdayHome).market
        // 토요일 저녁: 3시간.
        XCTAssertEqual(Refresh.nextRefresh(after: at("2026-12-12T20:10:00+09:00"), market: sat),
                       at("2026-12-12T23:10:00+09:00"))
        // 일요일 밤(토요일 묶음): 3시간.
        XCTAssertEqual(Refresh.nextRefresh(after: at("2026-12-13T22:00:00+09:00"), market: sat),
                       at("2026-12-14T01:00:00+09:00"))
        // 월요일 미국 개장 앞: 개장 10분 전에 깬다.
        XCTAssertEqual(Refresh.nextRefresh(after: at("2026-12-14T22:30:00+09:00"), market: sat),
                       at("2026-12-14T23:20:00+09:00"))
        // 묶음에 장 시각이 없으면 예전처럼 요일만 본다(토요일 1시간).
        XCTAssertEqual(Refresh.nextRefresh(after: at("2026-12-12T20:10:00+09:00"), market: nil),
                       at("2026-12-12T21:10:00+09:00"))
    }

    func testRefreshDuringSessions() {
        let m = market(today: "2026-12-15", open: true, session: "2026-12-15", usSession: "2026-12-14",
                       usOpen: "2026-12-15T23:30:00+09:00", usClose: "2026-12-16T06:00:00+09:00")
        XCTAssertEqual(Refresh.nextRefresh(after: at("2026-12-15T10:05:00+09:00"), market: m),
                       at("2026-12-15T10:20:00+09:00"))                       // 국내 장중 15분
        XCTAssertEqual(Refresh.nextRefresh(after: at("2026-12-15T08:00:00+09:00"), market: m),
                       at("2026-12-15T08:50:00+09:00"))                       // 개장 10분 전
        XCTAssertEqual(Refresh.nextRefresh(after: at("2026-12-15T17:00:00+09:00"), market: m),
                       at("2026-12-15T18:00:00+09:00"))                       // 장 밖 1시간
        XCTAssertEqual(Refresh.nextRefresh(after: at("2026-12-15T23:40:00+09:00"), market: m),
                       at("2026-12-16T00:10:00+09:00"))                       // 미국 장중 30분
    }

    func testEntryDatesRedrawAtMidnightAndClose() {
        let none = market(today: "2026-12-12", open: false, session: nil, usSession: "2026-12-11",
                          usOpen: "2026-12-14T23:30:00+09:00", usClose: "2026-12-15T06:00:00+09:00")
        XCTAssertEqual(Refresh.entryDates(from: at("2026-12-12T22:00:00+09:00"), market: none),
                       [at("2026-12-12T22:00:00+09:00"), at("2026-12-13T00:00:00+09:00")])
        let open = market(today: "2026-12-15", open: true, session: "2026-12-15", usSession: "2026-12-14",
                          usOpen: "2026-12-15T23:30:00+09:00", usClose: "2026-12-16T06:00:00+09:00")
        XCTAssertEqual(Refresh.entryDates(from: at("2026-12-15T15:20:00+09:00"), market: open),
                       [at("2026-12-15T15:20:00+09:00"), at("2026-12-15T15:30:00+09:00"),
                        at("2026-12-16T00:00:00+09:00")])
        XCTAssertEqual(Refresh.entryDates(from: at("2026-12-15T10:05:00+09:00"), market: open),
                       [at("2026-12-15T10:05:00+09:00"), at("2026-12-15T15:30:00+09:00"),
                        at("2026-12-16T00:00:00+09:00")])
    }

    func testLateReloadStillDatesFridayOnSaturday() {
        // 금요일 21:00 에 받고 다음 갱신은 22:00 — iOS 가 갱신을 토요일 아침까지 미뤄도(하루 갱신 한도)
        // 토요일 자정 칸이 이미 시간표에 있어야 금요일 등락이 「오늘」로 읽히지 않는다.
        let m = market(today: "2026-12-11", open: true, session: "2026-12-11", usSession: "2026-12-10",
                       usOpen: "2026-12-11T23:30:00+09:00", usClose: "2026-12-12T06:00:00+09:00")
        let now = at("2026-12-11T21:00:00+09:00")
        let next = Refresh.nextRefresh(after: now, market: m)
        XCTAssertEqual(next, at("2026-12-11T22:00:00+09:00"))
        let dates = Refresh.entryDates(from: now, market: m)
        XCTAssertTrue(dates.contains(at("2026-12-12T00:00:00+09:00")), "\(dates)")
        let snap = MarketSnapshot(quotes: [quote("KOSPI", asOf: "2026-12-11T15:45:00+09:00", state: "prev")],
                                  signal: nil, market: m, fetchedAt: now, stale: false)
        XCTAssertEqual(Labels.header(snap, now: dates.last!), "휴장 · 12/11 마감")
    }

    // MARK: 저장본

    func testSnapshotRoundTrip() throws {
        let snap = try snapshot(Self.saturdayHome)
        let back = try JSONDecoder().decode(MarketSnapshot.self, from: JSONEncoder().encode(snap))
        XCTAssertEqual(back, snap)
    }

    func testParseDates() {
        XCTAssertEqual(WidgetTime.parseDate("2026-11-23T13:40:45.764442+09:00"),
                       WidgetTime.parseDate("2026-11-23T13:40:45+09:00"))
        XCTAssertEqual(WidgetTime.parseAsOf("2026-12-11"), at("2026-12-11T00:00:00+09:00"))
        XCTAssertEqual(WidgetTime.lastWeekday(before: at("2026-12-14T08:00:00+09:00")), "2026-12-11")
    }
}
