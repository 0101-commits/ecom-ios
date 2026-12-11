import SwiftUI
import WidgetKit
import AppIntents

// MARK: - 설정(위젯 편집)

/// 관심 위젯 설정. 비워 두면 앱이 넘긴 관심 종목 전체(앱 → 위젯 칸이 열릴 때).
struct WatchConfig: WidgetConfigurationIntent {
    static var title: LocalizedStringResource = "관심 종목"
    static var description = IntentDescription("관심 종목이나 관심 그룹의 시세를 봅니다.")

    @Parameter(title: "관심 그룹", description: "앱에서 만든 관심 그룹 이름입니다. 비우면 관심 종목 전체를 봅니다.")
    var group: String?

    @Parameter(title: "종목 코드", description: "종목 코드를 쉼표로 구분해 넣습니다(예: 005930, AAPL). 넣으면 관심 종목 대신 이 종목을 봅니다.")
    var codes: String?
}

// MARK: - 시간표

struct WatchEntry: TimelineEntry {
    let date: Date
    let board: WatchBoard
}

struct WatchProvider: AppIntentTimelineProvider {
    func placeholder(in context: Context) -> WatchEntry {
        WatchEntry(date: Date(), board: .sample)
    }

    func snapshot(for configuration: WatchConfig, in context: Context) async -> WatchEntry {
        if context.isPreview { return WatchEntry(date: Date(), board: .sample) }
        return WatchEntry(date: Date(), board: await WatchFeed.load(codes: configuration.codes, group: configuration.group,
                                                                    limit: WatchLayout.count(context.family)))
    }

    func timeline(for configuration: WatchConfig, in context: Context) async -> Timeline<WatchEntry> {
        let board = await WatchFeed.load(codes: configuration.codes, group: configuration.group,
                                         limit: WatchLayout.count(context.family))
        return Timeline(entries: [WatchEntry(date: Date(), board: board)], policy: .after(MarketFeed.nextRefresh()))
    }
}

struct WatchWidget: Widget {
    var body: some WidgetConfiguration {
        AppIntentConfiguration(kind: WatchShare.widgetKind, intent: WatchConfig.self, provider: WatchProvider()) { entry in
            WatchWidgetView(entry: entry)
                .containerBackground(for: .widget) {
                    Color(uiColor: .systemBackground)
                }
        }
        .configurationDisplayName("ecom 관심 종목")
        .description("관심 종목이나 관심 그룹의 현재가와 등락률")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge, .accessoryRectangular, .accessoryInline])
    }
}

// MARK: - 크기별 종목 수

enum WatchLayout {
    static func count(_ f: WidgetFamily) -> Int {
        switch f {
        case .systemSmall: return 3
        case .systemMedium: return 6
        case .systemLarge: return 10
        case .accessoryRectangular: return 3
        case .accessoryInline: return 2
        default: return 3
        }
    }

    static func price(_ q: WatchQuote) -> String {
        guard let v = q.price else { return "—" }
        let f = NumberFormatter()
        f.numberStyle = .decimal
        f.locale = Locale(identifier: "ko_KR")
        f.minimumFractionDigits = q.kr ? 0 : 2
        f.maximumFractionDigits = q.kr ? 0 : 2
        return f.string(from: NSNumber(value: v)) ?? "—"
    }

    static func link(_ q: WatchQuote) -> URL { EcomLinks.deepLink(route: "#/i/\(q.code)") }
}

// MARK: - 화면

struct WatchWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: WatchEntry

    var body: some View {
        let b = entry.board
        let qs = Array(b.quotes.prefix(WatchLayout.count(family)))
        switch family {
        case .accessoryInline:
            Text(qs.isEmpty ? "ecom 관심" : qs.map { "\($0.name) \(Fmt.change($0.change))" }.joined(separator: " · "))
                .widgetURL(EcomLinks.deepLink(route: "#/watch"))
        case .accessoryRectangular:
            VStack(alignment: .leading, spacing: 1) {
                if qs.isEmpty {
                    Text("ecom 관심").font(.caption2.weight(.semibold)).widgetAccentable()
                    Text(b.empty ?? "종목 없음").font(.caption2).lineLimit(2)
                }
                ForEach(qs) { q in
                    HStack(spacing: 4) {
                        Text(q.name).font(.caption2).widgetAccentable()
                        Spacer(minLength: 2)
                        Text(Fmt.change(q.change)).font(.caption2.weight(.semibold)).monospacedDigit()
                    }
                    .lineLimit(1)
                }
            }
            .widgetURL(EcomLinks.deepLink(route: "#/watch"))
        default:
            VStack(alignment: .leading, spacing: family == .systemSmall ? 4 : 6) {
                HStack(spacing: 4) {
                    Text("ECOM").font(.caption2.weight(.bold)).foregroundStyle(Fmt.brand)
                    Text(b.title).font(.caption2.weight(.semibold)).lineLimit(1)
                    Spacer(minLength: 2)
                    if b.stale { Text("이전 값").font(.caption2).foregroundStyle(.secondary) }
                }
                if qs.isEmpty {
                    Text(b.empty ?? "보여 줄 종목이 없습니다.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else if family == .systemMedium {
                    // 두 단 — 왼쪽 앞 절반, 오른쪽 뒤 절반
                    let half = (qs.count + 1) / 2
                    HStack(alignment: .top, spacing: 14) {
                        column(Array(qs.prefix(half)))
                        column(Array(qs.dropFirst(half)))
                    }
                } else {
                    column(qs)
                }
                Spacer(minLength: 0)
            }
            .widgetURL(EcomLinks.deepLink(route: "#/watch"))
        }
    }

    private func column(_ qs: [WatchQuote]) -> some View {
        VStack(alignment: .leading, spacing: family == .systemLarge ? 6 : 4) {
            ForEach(qs) { q in
                Link(destination: WatchLayout.link(q)) { row(q) }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ q: WatchQuote) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(q.name).font(.caption2).foregroundStyle(.secondary).lineLimit(1)
                Spacer(minLength: 2)
                Text(Fmt.change(q.change)).font(.caption2.weight(.semibold)).foregroundStyle(Fmt.color(q.change)).lineLimit(1)
            }
            Text(WatchLayout.price(q))
                .font(.subheadline.weight(.semibold))
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
    }
}
