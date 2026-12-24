import Charts
import EcomNativeCore
import SwiftUI

struct MarketView: View {
    var body: some View {
        Loader(title: "시장", load: {
            async let home = Launch.api.home()
            // 세계 지수만 못 받아도 나머지는 보여 준다
            async let global = try? Launch.api.global()
            return try await (home, global)
        }) { data in
            let (h, g) = data
            if let lines = h.brief?.lines, !lines.isEmpty {
                Block(title: "오늘 요약", asOf: h.brief?.asOf) {
                    ForEach(lines, id: \.self) { Text($0).fixedSize(horizontal: false, vertical: true) }
                }
            }
            if let c = h.kospiChart?.m3, c.count > 1 { KospiCard(q: h.strip.first { $0.id == "kospi" }, days: c) }
            Block(title: "주요 지표", asOf: h.asOf) {
                VStack(spacing: 0) { ForEach(h.strip) { QuoteRow(q: $0); if $0.id != h.strip.last?.id { Divider() } } }
            }
            if let t = h.investors?.today { InvestorsCard(day: t, unit: h.investors?.unit ?? "억원") }
            if g == nil {
                Block(title: "세계 지수") { Text("세계 지수를 받지 못했습니다. 화면을 아래로 당기면 다시 받습니다.").foregroundStyle(.secondary) }
            }
            if let i = g?.views.indices, !i.isEmpty {
                Block(title: "세계 지수") {
                    VStack(spacing: 0) { ForEach(i) { QuoteRow(q: $0); if $0.id != i.last?.id { Divider() } } }
                }
            }
            if let s = h.schedule, !s.isEmpty {
                Block(title: "다가오는 일정") {
                    ForEach(s) { e in
                        HStack { Text(e.name); Spacer(); Text([Fmt.asOf(e.date), e.time].compactMap { $0 }.joined(separator: " ")).foregroundStyle(.secondary) }
                    }
                }
            }
        }
    }
}

private struct KospiCard: View {
    let q: Quote?
    let days: [DayValue]
    @State private var picked: Date?

    var body: some View {
        let shown = picked.flatMap { p in days.min { abs(($0.date ?? .distantPast).timeIntervalSince(p)) < abs(($1.date ?? .distantPast).timeIntervalSince(p)) } }
        let lo = days.map(\.value).min() ?? 0, hi = days.map(\.value).max() ?? 1
        let color = Theme.move((days.last?.value ?? 0) - (days.first?.value ?? 0))
        Block(title: "코스피 3개월", asOf: shown?.day ?? q?.asOf) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(Fmt.number(shown?.value ?? q?.value)).font(.title.bold()).monospacedDigit()
                if shown == nil { Text(Fmt.pct(q?.changePct)).monospacedDigit().foregroundStyle(Theme.move(q?.changePct)) }
            }
            if shown == nil, let r = q?.reasonShort { Text(r).font(.subheadline).foregroundStyle(.secondary) }
            Chart {
                ForEach(days) { d in
                    if let x = d.date { LineMark(x: .value("날짜", x), y: .value("코스피", d.value)).foregroundStyle(color) }
                }
                if let shown, let x = shown.date {
                    RuleMark(x: .value("날짜", x)).foregroundStyle(.gray.opacity(0.4))
                    PointMark(x: .value("날짜", x), y: .value("코스피", shown.value)).foregroundStyle(color)
                }
            }
            .chartYScale(domain: lo...max(hi, lo + 1))
            .chartXAxis { AxisMarks(values: .stride(by: .month)) { AxisValueLabel(format: .dateTime.month(.defaultDigits).locale(Locale(identifier: "ko_KR"))) } }
            .chartXSelection(value: $picked)
            .frame(height: 180)
        }
    }
}

private struct InvestorsCard: View {
    let day: Home.Investors.Day
    let unit: String
    var body: some View {
        Block(title: "코스피 투자자별 순매수", asOf: day.date) {
            HStack {
                cell("외국인", day.foreign); cell("기관", day.inst); cell("개인", day.retail)
            }
        }
    }
    private func cell(_ name: String, _ v: Double?) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(name).font(.subheadline).foregroundStyle(.secondary)
            Text((v ?? 0) > 0 ? "+" + Fmt.number(v, 0) : Fmt.number(v, 0)).fontWeight(.semibold).monospacedDigit().foregroundStyle(Theme.move(v))
            Text(unit).font(.caption).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
