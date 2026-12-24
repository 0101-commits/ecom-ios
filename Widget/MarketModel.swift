import Foundation

// 위젯의 순수 규칙 — 자료 읽기 · 기준일 꼬리표 · 갱신 시각.
// Foundation 만 쓴다: `swift test`(Package.swift)가 이 파일 하나를 따로 시험한다.

/// 위젯 한 칸에 보이는 시세 — 홈 묶음(bundles/home.json) strip 한 칸.
struct Quote: Codable, Hashable, Identifiable {
    let key: String
    let name: String
    let value: Double?
    /// 등락률(%).
    let change: Double?
    /// 값의 기준 시각 · 날짜(묶음 그대로 — "2026-12-11" 또는 "2026-12-11T20:30:07+09:00").
    var asOf: String? = nil
    /// 묶음이 판정한 상태: live · prev · stale · kept · missing.
    var state: String? = nil
    /// live 칸의 실시간 기한. 이 시각이 지나면 실시간이 아니다.
    var liveUntil: String? = nil
    var id: String { key }
}

/// 오늘(한국 시각) 경보 · 주의 요약.
struct SignalSummary: Codable, Hashable {
    let alarms: Int
    let alerts: Int
    let level: String?
    let title: String?
    let route: String?
    /// 센 날(한국 날짜). 다른 날 화면에는 「오늘」 수로 보이지 않는다.
    var day: String? = nil

    var isQuiet: Bool { alarms == 0 && alerts == 0 }
}

/// 장 하나의 상태 — 묶음 market(국내) · market.us(미국)의 칸. 시각은 한국 시각 ISO.
struct MarketSession: Codable, Hashable {
    var state: String? = nil
    /// 마지막(또는 지금) 정규 세션 날짜. 모르면 nil.
    var session: String? = nil
    /// 국내 = 묶음을 만든 날의 정규장, 미국 = 지금(또는 다음) 정규장. 장이 서지 않는 날은 nil.
    var openAt: String? = nil
    var closeAt: String? = nil
    var nextOpen: String? = nil
}

struct MarketState: Codable, Hashable {
    var kr: MarketSession
    /// 묶음을 만든 날(한국 날짜).
    var today: String? = nil
    var us: MarketSession? = nil
}

struct MarketSnapshot: Codable, Hashable {
    let quotes: [Quote]
    let signal: SignalSummary?
    var market: MarketState? = nil
    let fetchedAt: Date
    /// 받기에 실패해 저장해 둔 값을 보이는 중.
    var stale: Bool

    func quote(_ key: String) -> Quote? { quotes.first { $0.key == key } }

    static let sample = MarketSnapshot(
        quotes: [
            Quote(key: "KOSPI", name: "코스피", value: 4699.32, change: -3.50),
            Quote(key: "KOSDAQ", name: "코스닥", value: 625.98, change: -3.02),
            Quote(key: "USDKRW", name: "원·달러", value: 1349.8, change: 0.27),
            Quote(key: "SP500", name: "S&P 500", value: 7175.83, change: -2.0),
            Quote(key: "NASDAQ", name: "나스닥", value: 23879.2, change: -2.24),
        ],
        signal: SignalSummary(alarms: 2, alerts: 2, level: "alarm",
                              title: "코스피 매도 사이드카 발동", route: nil),
        market: nil, fetchedAt: Date(), stale: false)
}

/// 칸 꼬리표 — 값이 언제 것인지. text 가 비면 숨긴다.
struct CellTag: Hashable {
    /// 「12/11 마감」 · 「12/10 기준」 · 「10:04 기준」 · 「직전 값」
    let text: String
    /// 좁은 자리(잠금 화면 · 작은 위젯)용: 「12/11」 · 「10:04」 · 「직전」
    let short: String
    /// 원천이 늦거나 되살린 값 — 꼬리표를 눈에 띄게.
    let late: Bool
    /// 지금 움직임이라 부를 수 없을 만큼 묵은 값(직전 값 · 마지막 세션보다 앞선 날 · 2시간 넘은 장중 값) — 등락 색을 끈다.
    var dim: Bool = false

    static let none = CellTag(text: "", short: "", late: false)
    var isEmpty: Bool { text.isEmpty }
}

// MARK: - 시각

enum WidgetTime {
    static var kst: TimeZone { TimeZone(identifier: "Asia/Seoul")! }

    static var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = kst
        return cal
    }

    private static func formatter(_ format: String) -> DateFormatter {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = kst
        f.dateFormat = format
        return f
    }

    /// 한국 날짜 "2026-12-11".
    static func dayString(_ date: Date) -> String { formatter("yyyy-MM-dd").string(from: date) }
    /// 「12/11」
    static func md(_ date: Date) -> String { formatter("M/d").string(from: date) }
    /// 「13:40」
    static func hm(_ date: Date) -> String { formatter("HH:mm").string(from: date) }

    /// "2026-11-23T13:40:45.764442+09:00" — 소수점 아래 자릿수가 들쭉날쭉해 떼고 읽는다.
    static func parseDate(_ s: String?) -> Date? {
        guard var s else { return nil }
        if let dot = s.firstIndex(of: "."),
           let tz = s[dot...].firstIndex(where: { $0 == "+" || $0 == "-" || $0 == "Z" }) {
            s.removeSubrange(dot..<tz)
        }
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime]
        return f.date(from: s)
    }

    /// 날짜만 있는 값("2026-12-11")인가.
    static func isDateOnly(_ s: String) -> Bool {
        s.range(of: #"^\d{4}-\d{2}-\d{2}$"#, options: .regularExpression) != nil
    }

    /// 기준 시각 — 날짜만 있으면 그날 한국 시각 자정으로 읽는다.
    static func parseAsOf(_ s: String?) -> Date? {
        guard let s else { return nil }
        return isDateOnly(s) ? parseDate(s + "T00:00:00+09:00") : parseDate(s)
    }

    /// 오늘(한국) 바로 앞 평일. 휴장일 달력은 모른다 — 묶음이 세션 날짜를 모를 때만 쓴다.
    static func lastWeekday(before now: Date) -> String {
        let cal = calendar
        var d = cal.date(byAdding: .day, value: -1, to: now)!
        while cal.isDateInWeekend(d) { d = cal.date(byAdding: .day, value: -1, to: d)! }
        return dayString(d)
    }

    static func isWeekend(_ now: Date) -> Bool { calendar.isDateInWeekend(now) }

    /// 다음 한국 자정.
    static func nextMidnight(after now: Date) -> Date {
        let cal = calendar
        return cal.date(byAdding: .day, value: 1, to: cal.startOfDay(for: now))!
    }
}

// MARK: - 묶음 읽기

enum HomeBundle {
    /// 받는 파일 — 화면과 같은 홈 묶음(약 22KB). data.json(약 1.5MB) 통째를 받지 않는다.
    static let path = "bundles/home.json"
    /// 경보 · 주의 원장(최근 7일).
    static let eventsPath = "events/latest.json"

    /// 표시 순서 · 이름 · 묶음 strip id.
    static let items: [(key: String, name: String, id: String)] = [
        ("KOSPI", "코스피", "kospi"),
        ("KOSDAQ", "코스닥", "kosdaq"),
        ("USDKRW", "원·달러", "usdkrw"),
        ("SP500", "S&P 500", "sp500"),
        ("NASDAQ", "나스닥", "nasdaq"),
    ]

    /// bundles/home.json → 칸 다섯 + 장 상태. strip 이 없거나 값이 하나도 없으면 nil(저장해 둔 값을 쓰게).
    static func parse(_ json: Any) -> (quotes: [Quote], market: MarketState?)? {
        guard let root = json as? [String: Any],
              let strip = root["strip"] as? [[String: Any]] else { return nil }
        var byId: [String: [String: Any]] = [:]
        for cell in strip {
            if let id = cell["id"] as? String { byId[id] = cell }
        }
        let quotes = items.map { item -> Quote in
            let cell = byId[item.id]
            return Quote(key: item.key, name: item.name,
                         value: number(cell?["value"]),
                         change: number(cell?["changePct"]),
                         asOf: cell?["asOf"] as? String,
                         state: cell == nil ? "missing" : cell?["state"] as? String,
                         liveUntil: cell?["liveUntil"] as? String)
        }
        guard quotes.contains(where: { $0.value != nil }) else { return nil }
        return (quotes, market(root["market"]))
    }

    static func market(_ any: Any?) -> MarketState? {
        guard let m = any as? [String: Any] else { return nil }
        return MarketState(kr: session(m), today: m["today"] as? String,
                           us: (m["us"] as? [String: Any]).map(session))
    }

    private static func session(_ m: [String: Any]) -> MarketSession {
        MarketSession(state: m["state"] as? String, session: m["session"] as? String,
                      openAt: m["openAt"] as? String, closeAt: m["closeAt"] as? String,
                      nextOpen: m["nextOpen"] as? String)
    }

    /// 오늘 경보 · 주의 수와 가장 최근 것 하나(events/latest.json 행).
    static func summarize(_ rows: [[String: Any]], now: Date = Date()) -> SignalSummary {
        let today = WidgetTime.dayString(now)
        let todays = rows.filter { row in
            guard let level = row["level"] as? String, level == "alarm" || level == "alert",
                  let ts = row["ts"] as? String else { return false }
            return ts.prefix(10) == today
        }
        .sorted { ($0["ts"] as? String ?? "") > ($1["ts"] as? String ?? "") }

        let alarms = todays.filter { ($0["level"] as? String) == "alarm" }
        let lead = alarms.first ?? todays.first
        return SignalSummary(alarms: alarms.count,
                             alerts: todays.count - alarms.count,
                             level: lead?["level"] as? String,
                             title: lead?["title"] as? String,
                             route: lead?["url"] as? String,
                             day: today)
    }

    static func number(_ any: Any?) -> Double? {
        if let n = any as? NSNumber { return n.doubleValue }
        if let s = any as? String { return Double(s) }
        return nil
    }
}

// MARK: - 꼬리표

enum Labels {
    /// 칸 하나의 꼬리표(숨기기 전). 묶음 상태와 값의 날짜를 지금(now)에 댄다.
    /// - 직전 값(kept) → 「직전 값」
    /// - 실시간 기한 안의 값 → 숨김(기준 시각이 한국 자정 앞이어도 — 미국 장 · 원·달러는 자정을 넘는다)
    /// - 오늘이 아닌 날의 종가 → 그 장의 마지막 세션이면 「12/11 마감」, 더 앞선 날이면 「12/10 기준」(늦음)
    /// - 오늘이 아닌 날의 장중 값(마감 전 시각) → 12시간 안이면 「23:58 기준」, 넘으면 「12/11 기준」(늦음) — 「마감」이 아니다
    /// - 오늘 날짜만 있는 값 · 오늘 장 마감 뒤에 확인된 값 → 숨김
    /// - 오늘 장중 시각인데 실시간이 아닌 값 → 「10:04 기준」(늦음, 2시간이 넘으면 등락 색도 끈다)
    static func cellTag(_ q: Quote?, market: MarketState?, now: Date) -> CellTag {
        guard let q, q.value != nil else { return .none }
        if q.state == "kept" { return CellTag(text: "직전 값", short: "직전", late: true, dim: true) }
        guard let s = q.asOf, let t = WidgetTime.parseAsOf(s) else {
            return q.state == "stale" ? CellTag(text: "지연", short: "지연", late: true, dim: true) : .none
        }
        if q.state == "live", isLive(q, now: now) { return .none }
        let day = WidgetTime.dayString(t)
        if day != WidgetTime.dayString(now) {
            let md = WidgetTime.md(t)
            if !isCloseValue(q.key, asOf: s, at: t) {
                let age = now.timeIntervalSince(t)
                guard age < 12 * 3600 else { return CellTag(text: "\(md) 기준", short: md, late: true, dim: true) }
                let hm = WidgetTime.hm(t)
                return CellTag(text: "\(hm) 기준", short: hm, late: true, dim: age >= 2 * 3600)
            }
            return sessionDays(q.key, market: market, now: now).contains(day)
                ? CellTag(text: "\(md) 마감", short: md, late: false)
                : CellTag(text: "\(md) 기준", short: md, late: true, dim: true)
        }
        if WidgetTime.isDateOnly(s) { return .none }
        if let close = closeAt(q.key, market: market), WidgetTime.dayString(close) == day,
           t >= close, now >= close {
            return .none
        }
        let hm = WidgetTime.hm(t)
        return CellTag(text: "\(hm) 기준", short: hm, late: true, dim: now.timeIntervalSince(t) >= 2 * 3600)
    }

    /// 머리 줄 — 국내 장 상태와 값의 날짜. 「장중 10:04」 · 「개장 전 · 12/14 마감」 · 「휴장 · 12/11 마감」 · 「장 마감」.
    static func header(_ snap: MarketSnapshot, now: Date) -> String {
        var parts: [String] = []
        let status = krStatus(snap.market, now: now)
        if status == "장중" {
            let k = snap.quote("KOSPI")
            if let k, k.state == "live", isLive(k, now: now), let s = k.asOf, !WidgetTime.isDateOnly(s),
               let t = WidgetTime.parseAsOf(s), WidgetTime.dayString(t) == WidgetTime.dayString(now) {
                parts.append("장중 \(WidgetTime.hm(t))")
            } else {
                parts.append("장중")
            }
        } else {
            if let status { parts.append(status) }
            if let lead = headerLead(snap, now: now) { parts.append(lead.text) }
        }
        if snap.stale { parts.append("이전 값") }
        return parts.joined(separator: " · ")
    }

    /// 칸에 보일 꼬리표 — 머리 줄이 이미 말한 날짜(「12/11 마감」)는 칸마다 되풀이하지 않는다.
    static func visibleTag(_ q: Quote?, snap: MarketSnapshot, now: Date) -> CellTag {
        let tag = cellTag(q, market: snap.market, now: now)
        if !tag.isEmpty, let lead = headerLead(snap, now: now), tag == lead { return .none }
        return tag
    }

    /// 오늘 센 경보 · 주의만. 날이 바뀌었으면 nil(「오늘」이라 부를 수 없다).
    static func todaySignal(_ snap: MarketSnapshot, now: Date) -> SignalSummary? {
        guard let s = snap.signal else { return nil }
        if let day = s.day, day != WidgetTime.dayString(now) { return nil }
        return s
    }

    /// 국내 장 상태: 장중 · 개장 전 · 장 마감 · 휴장. 묶음 장 시각을 지금에 댄다. 모르면 nil.
    static func krStatus(_ market: MarketState?, now: Date) -> String? {
        guard let m = market else { return nil }
        let today = WidgetTime.dayString(now)
        if let o = WidgetTime.parseDate(m.kr.openAt), let c = WidgetTime.parseDate(m.kr.closeAt),
           WidgetTime.dayString(o) == today {
            if now < o { return "개장 전" }
            return now < c ? "장중" : "장 마감"
        }
        if m.today == today { return m.kr.openAt == nil ? "휴장" : nil }
        // 묶음이 다른 날 것 — 주말만 휴장이라 말할 수 있다.
        return WidgetTime.isWeekend(now) ? "휴장" : nil
    }

    // MARK: 도우미

    /// 장이 닫혔을 때 머리 줄에 싣는 날짜 = 코스피 꼬리표(마지막 세션 「M/d 마감」일 때만).
    private static func headerLead(_ snap: MarketSnapshot, now: Date) -> CellTag? {
        guard krStatus(snap.market, now: now) != "장중" else { return nil }
        let k = cellTag(snap.quote("KOSPI"), market: snap.market, now: now)
        return k.isEmpty || k.late ? nil : k
    }

    private static func isLive(_ q: Quote, now: Date) -> Bool {
        guard let until = WidgetTime.parseDate(q.liveUntil) else { return true }
        return now <= until
    }

    /// 그날 장을 닫은 값인가. 날짜만 있는 값(묶음이 「마지막 세션 날짜」로 적은 값) = 예.
    /// 시각이 붙은 국내 지수는 그날 15:30(한국) 뒤에 확인된 값만 종가다(묶음 build_bundles 와 같은 선).
    /// 시각이 붙은 미국 지수 · 원·달러는 묶음이 실시간일 때만 싣는 장중 시세다 — 종가가 아니다.
    private static func isCloseValue(_ key: String, asOf s: String, at t: Date) -> Bool {
        if WidgetTime.isDateOnly(s) { return true }
        guard isKR(key), let close = WidgetTime.parseDate(WidgetTime.dayString(t) + "T15:30:00+09:00") else {
            return false
        }
        return t >= close
    }

    private static func isKR(_ key: String) -> Bool { key == "KOSPI" || key == "KOSDAQ" }
    private static func isUS(_ key: String) -> Bool { key == "SP500" || key == "NASDAQ" }

    /// 그 칸의 「마지막 세션」 날짜들. 국내 지수 = 국내 세션, 미국 지수 = 미국 세션, 원·달러(24시간) = 둘 다.
    /// 묶음이 모르면(주말 · 달력 모름) 바로 앞 평일.
    private static func sessionDays(_ key: String, market: MarketState?, now: Date) -> Set<String> {
        var out = Set<String>()
        if !isUS(key), let s = market?.kr.session { out.insert(s) }
        if !isKR(key), let s = market?.us?.session { out.insert(s) }
        if out.isEmpty { out.insert(WidgetTime.lastWeekday(before: now)) }
        return out
    }

    private static func closeAt(_ key: String, market: MarketState?) -> Date? {
        if isKR(key) { return WidgetTime.parseDate(market?.kr.closeAt) }
        if isUS(key) { return WidgetTime.parseDate(market?.us?.closeAt) }
        return nil
    }
}

// MARK: - 갱신 시각

enum Refresh {
    static let pad: TimeInterval = 10 * 60

    /// 다음 갱신 시각. 국내 장중 15분 · 미국 장중 30분 · 장 밖 1시간 · 국내가 쉬는 날(주말 · 휴장일) 3시간,
    /// 단 다음 개장 10분 전에는 깨어 있는다. 장 시각은 묶음 market 칸에서 읽고, 없으면 요일만 본다.
    /// 실제 갱신 횟수는 iOS 가 정한다.
    static func nextRefresh(after now: Date = Date(), market: MarketState? = nil) -> Date {
        guard let m = market else { return now.addingTimeInterval(weekdayStep(now)) }
        if within(now, m.kr.openAt, m.kr.closeAt) { return now.addingTimeInterval(15 * 60) }
        if within(now, m.us?.openAt, m.us?.closeAt) { return now.addingTimeInterval(30 * 60) }
        let offDay = Labels.krStatus(m, now: now) == "휴장"
        var next = now.addingTimeInterval(offDay ? 3 * 3600 : 3600)
        let opens = [m.kr.openAt, m.kr.nextOpen, m.us?.openAt, m.us?.nextOpen]
            .compactMap { WidgetTime.parseDate($0) }
            .filter { $0 > now }
        if let open = opens.min(), open.addingTimeInterval(-pad) < next {
            next = max(now.addingTimeInterval(15 * 60), open.addingTimeInterval(-pad))
        }
        return next
    }

    /// 한 번 받은 값으로 미리 그려 둘 시각들 — 지금 · 한국 자정(「오늘」이 바뀐다) · 국내 개장 · 마감, 앞으로 하루 안.
    /// 위젯은 entry.date 를 「지금」으로 그린다. 다음 갱신 시각 뒤의 칸도 넣는다 — iOS 가 갱신을 미뤄도(하루 갱신 한도)
    /// 자정이 지나면 날짜 꼬리표가 붙는다. 갱신이 오면 새 시간표가 이것을 통째로 바꾼다.
    static func entryDates(from now: Date, market: MarketState?, horizon: TimeInterval = 24 * 3600) -> [Date] {
        var marks = [WidgetTime.nextMidnight(after: now)]
        marks += [market?.kr.openAt, market?.kr.closeAt].compactMap { WidgetTime.parseDate($0) }
        let end = now.addingTimeInterval(horizon)
        let inside = Set(marks.filter { $0 > now && $0 <= end })
        return [now] + inside.sorted()
    }

    /// 묶음에 장 시각이 없을 때(옛 묶음): 요일만 본다. 한국 장중 15분 · 미국 장중 30분 · 그 밖 1시간.
    static func weekdayStep(_ now: Date) -> TimeInterval {
        let c = WidgetTime.calendar.dateComponents([.weekday, .hour, .minute], from: now)
        let minutes = (c.hour ?? 0) * 60 + (c.minute ?? 0)
        let weekday = c.weekday ?? 1 // 1 = 일요일
        let krOpen = (2...6).contains(weekday) && minutes >= 8 * 60 + 50 && minutes <= 15 * 60 + 40
        // 미국 장(한국 시각 22:30~06:10) — 화~토 새벽 포함.
        let usEvening = (2...6).contains(weekday) && minutes >= 22 * 60 + 30
        let usMorning = (3...7).contains(weekday) && minutes <= 6 * 60 + 10
        return krOpen ? 15 * 60 : (usEvening || usMorning) ? 30 * 60 : 60 * 60
    }

    private static func within(_ now: Date, _ open: String?, _ close: String?) -> Bool {
        guard let o = WidgetTime.parseDate(open), let c = WidgetTime.parseDate(close) else { return false }
        return now >= o.addingTimeInterval(-pad) && now <= c.addingTimeInterval(pad)
    }
}
