import UIKit
import SwiftUI
import WidgetKit

// MARK: - 시간표

struct MarketEntry: TimelineEntry {
    let date: Date
    let snapshot: MarketSnapshot?
}

struct MarketProvider: TimelineProvider {
    func placeholder(in context: Context) -> MarketEntry {
        MarketEntry(date: Date(), snapshot: .sample)
    }

    func getSnapshot(in context: Context, completion: @escaping (MarketEntry) -> Void) {
        if context.isPreview {
            completion(MarketEntry(date: Date(), snapshot: .sample))
            return
        }
        Task {
            let snap = await MarketFeed.load()
            completion(MarketEntry(date: Date(), snapshot: snap))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<MarketEntry>) -> Void) {
        Task {
            let snap = await MarketFeed.load()
            let now = Date()
            let next = Refresh.nextRefresh(after: now, market: snap?.market)
            // 자정 · 국내 개장 · 마감에도 다시 그린다(다음 갱신 뒤 칸 포함) — iOS 가 갱신을 미뤄도 「오늘」이 바뀌면 날짜 꼬리표가 붙는다.
            let entries = Refresh.entryDates(from: now, market: snap?.market)
                .map { MarketEntry(date: $0, snapshot: snap) }
            completion(Timeline(entries: entries, policy: .after(next)))
        }
    }
}

// MARK: - 위젯

@main
struct EcomWidgetBundle: WidgetBundle {
    var body: some Widget {
        MarketWidget()
    }
}

struct MarketWidget: Widget {
    let kind = "EcomMarket"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: MarketProvider()) { entry in
            MarketWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    Color(uiColor: .systemBackground)
                }
        }
        .configurationDisplayName("ecom 시세")
        .description("코스피, 코스닥, 원·달러, 미국 지수와 오늘 경보, 주의")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

// MARK: - 표기

enum Fmt {
    static let up = Color(red: 0xE0 / 255, green: 0x44 / 255, blue: 0x3E / 255)
    static let down = Color(red: 0x3E / 255, green: 0x7B / 255, blue: 0xE0 / 255)
    static let brand = Color(red: 0, green: 80 / 255, blue: 52 / 255)

    static func value(_ q: Quote?) -> String {
        guard let q, let v = q.value else { return "—" }
        let digits: Int
        switch q.key {
        case "USDKRW": digits = 1
        case "NASDAQ": digits = 0
        default: digits = 2
        }
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = Locale(identifier: "ko_KR")
        f.minimumFractionDigits = digits
        f.maximumFractionDigits = digits
        return f.string(from: NSNumber(value: v)) ?? "—"
    }

    static func change(_ c: Double?) -> String {
        guard let c else { return "—" }
        let mark = c > 0 ? "▲" : (c < 0 ? "▼" : "")
        return mark + String(format: "%.2f%%", abs(c))
    }

    /// 등락 색. 묵은 값(꼬리표 dim)은 지금 움직임이 아니므로 색을 끈다.
    static func color(_ c: Double?, dim: Bool = false) -> Color {
        guard let c, c != 0, !dim else { return .secondary }
        return c > 0 ? up : down
    }

    static func tagColor(_ tag: CellTag) -> Color { tag.late ? .orange : .secondary }

    static func signalHead(_ s: SignalSummary) -> String {
        if s.isQuiet { return "오늘 경보·주의 없음" }
        var parts: [String] = []
        if s.alarms > 0 { parts.append("경보 \(s.alarms)") }
        if s.alerts > 0 { parts.append("주의 \(s.alerts)") }
        return parts.joined(separator: " · ")
    }
}

// MARK: - 화면

struct MarketWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: MarketEntry

    var body: some View {
        if let snap = entry.snapshot {
            // 「지금」은 entry.date — 미리 그려 둔 칸(자정 등)도 그 시각 기준으로 날짜를 단다.
            switch family {
            case .systemMedium: MediumView(snap: snap, now: entry.date)
            case .accessoryRectangular: LockRectView(snap: snap, now: entry.date)
            case .accessoryInline: LockInlineView(snap: snap, now: entry.date)
            default: SmallView(snap: snap, now: entry.date)
            }
        } else {
            VStack(spacing: 4) {
                Text("ecom").font(.headline)
                Text("시세를 받지 못했습니다").font(.caption).foregroundStyle(.secondary)
            }
            .widgetURL(EcomLinks.deepLink())
        }
    }
}

/// 머리 줄 — 국내 장 상태와 값의 날짜(「휴장 · 12/11 마감」). 수집 시각이 아니다.
private struct Header: View {
    let snap: MarketSnapshot
    let now: Date

    var body: some View {
        HStack(spacing: 4) {
            Text("ECOM")
                .font(.caption2.weight(.bold))
                .foregroundStyle(Fmt.brand)
            Spacer(minLength: 2)
            Text(Labels.header(snap, now: now))
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }
}

/// 이름 · 값 · 등락을 두 줄로. 머리 줄과 다른 날의 값이면 이름 옆에 꼬리표(「12/14 마감」).
private struct QuoteBlock: View {
    let quote: Quote?
    let name: String
    let snap: MarketSnapshot
    let now: Date
    var compact = false

    var body: some View {
        let tag = Labels.visibleTag(quote, snap: snap, now: now)
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(name)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .layoutPriority(1)
                if !tag.isEmpty {
                    Text(compact ? tag.short : tag.text)
                        .font(.caption2)
                        .foregroundStyle(Fmt.tagColor(tag))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: 2)
                Text(Fmt.change(quote?.change))
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(Fmt.color(quote?.change, dim: tag.dim))
                    .lineLimit(1)
                    .layoutPriority(2)
            }
            Text(Fmt.value(quote))
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }
}

private struct SignalLine: View {
    let signal: SignalSummary?

    var body: some View {
        if let s = signal {
            HStack(spacing: 4) {
                Circle()
                    .fill(s.alarms > 0 ? Fmt.up : (s.alerts > 0 ? Color.orange : Color.secondary.opacity(0.4)))
                    .frame(width: 6, height: 6)
                Text(Fmt.signalHead(s))
                    .font(.caption2.weight(.semibold))
                    .lineLimit(1)
                    .layoutPriority(1)
                if let title = s.title, !s.isQuiet {
                    Text(title)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
        }
    }
}

struct SmallView: View {
    let snap: MarketSnapshot
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Header(snap: snap, now: now)
            QuoteBlock(quote: snap.quote("KOSPI"), name: "코스피", snap: snap, now: now, compact: true)
            QuoteBlock(quote: snap.quote("KOSDAQ"), name: "코스닥", snap: snap, now: now, compact: true)
            QuoteBlock(quote: snap.quote("USDKRW"), name: "원·달러", snap: snap, now: now, compact: true)
            Spacer(minLength: 0)
            if let s = Labels.todaySignal(snap, now: now), !s.isQuiet {
                HStack(spacing: 4) {
                    Circle().fill(s.alarms > 0 ? Fmt.up : Color.orange).frame(width: 6, height: 6)
                    Text(Fmt.signalHead(s)).font(.caption2.weight(.semibold)).lineLimit(1)
                }
            }
        }
        .widgetURL(EcomLinks.deepLink())
    }
}

struct MediumView: View {
    let snap: MarketSnapshot
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Header(snap: snap, now: now)
            HStack(alignment: .top, spacing: 14) {
                VStack(alignment: .leading, spacing: 5) {
                    QuoteBlock(quote: snap.quote("KOSPI"), name: "코스피", snap: snap, now: now)
                    QuoteBlock(quote: snap.quote("KOSDAQ"), name: "코스닥", snap: snap, now: now)
                    QuoteBlock(quote: snap.quote("USDKRW"), name: "원·달러", snap: snap, now: now)
                }
                VStack(alignment: .leading, spacing: 5) {
                    QuoteBlock(quote: snap.quote("SP500"), name: "S&P 500", snap: snap, now: now)
                    QuoteBlock(quote: snap.quote("NASDAQ"), name: "나스닥", snap: snap, now: now)
                }
            }
            Spacer(minLength: 0)
            if let s = Labels.todaySignal(snap, now: now) {
                Link(destination: EcomLinks.deepLink(route: s.isQuiet ? nil : s.route)) {
                    SignalLine(signal: s)
                }
            }
        }
        .widgetURL(EcomLinks.deepLink())
    }
}

/// 잠금 화면엔 머리 줄이 없다 — 오늘이 아닌 값은 줄마다 날짜(「12/11」)를 단다.
struct LockRectView: View {
    let snap: MarketSnapshot
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            row("코스피", snap.quote("KOSPI"))
            row("원·달러", snap.quote("USDKRW"))
            row("나스닥", snap.quote("NASDAQ"))
        }
        .widgetURL(EcomLinks.deepLink())
    }

    private func row(_ name: String, _ q: Quote?) -> some View {
        let tag = Labels.cellTag(q, market: snap.market, now: now)
        return HStack(spacing: 4) {
            Text(name).font(.caption2).widgetAccentable()
            if !tag.isEmpty {
                Text(tag.short).font(.caption2).foregroundStyle(.secondary)
            }
            Spacer(minLength: 2)
            Text(Fmt.value(q)).font(.caption2.weight(.semibold)).monospacedDigit()
            Text(Fmt.change(q?.change)).font(.caption2).monospacedDigit()
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }
}

struct LockInlineView: View {
    let snap: MarketSnapshot
    let now: Date

    var body: some View {
        let k = snap.quote("KOSPI")
        let tag = Labels.cellTag(k, market: snap.market, now: now)
        let day = tag.isEmpty ? "" : " \(tag.short)"
        Text("코스피\(day) \(Fmt.change(k?.change)) · 원·달러 \(Fmt.value(snap.quote("USDKRW")))")
            .widgetURL(EcomLinks.deepLink())
    }
}
