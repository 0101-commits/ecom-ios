import EcomNativeCore
import SwiftUI

/// 색의 원본은 economic-site 의 index.html(SEED 브리지)이다. 한국 시장 관례대로 오르면 빨강, 내리면 파랑.
enum Theme {
    static let brand = Color(hex: 0x135FCD)
    static let bg = Color(hex: 0xF3F4F5)
    static let up = Color(hex: 0xCA1D13)
    static let down = Color(hex: 0x135FCD)
    static func move(_ v: Double?) -> Color { (v ?? 0) > 0 ? up : (v ?? 0) < 0 ? down : .secondary }
}

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB, red: Double(hex >> 16 & 0xFF) / 255, green: Double(hex >> 8 & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
    }
}

extension View {
    func card(_ padding: CGFloat = 16) -> some View {
        self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(.white, in: RoundedRectangle(cornerRadius: 16))
    }
}

/// 제목과 기준 시각이 달린 묶음
struct Block<Content: View>: View {
    let title: String
    var asOf: String?
    @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(.headline)
                Spacer()
                if let asOf, !Fmt.asOf(asOf).isEmpty { Text("\(Fmt.asOf(asOf)) 기준").font(.caption).foregroundStyle(.secondary) }
            }
            content
        }
        .card()
    }
}

struct QuoteRow: View {
    let q: Quote
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(q.name)
                Text(note).font(.caption).foregroundStyle(late ? Color(hex: 0x8A5C00) : .secondary)
            }
            Spacer(minLength: 8)
            if q.points.count > 1 { Spark(points: q.points, color: Theme.move(q.changePct ?? q.change)).frame(width: 56, height: 26) }
            VStack(alignment: .trailing, spacing: 2) {
                Text(value).monospacedDigit().fontWeight(.semibold)
                Text(q.changePct != nil ? Fmt.pct(q.changePct) : change).font(.subheadline).monospacedDigit().foregroundStyle(Theme.move(q.changePct ?? q.change))
            }
            .frame(minWidth: 96, alignment: .trailing)
        }
        .padding(.vertical, 6)
        .accessibilityElement(children: .combine)
    }
    private var late: Bool { q.state == "stale" || q.state == "kept" }
    private var note: String { (late ? "지연, " : "") + Fmt.asOf(q.asOf) }
    private var value: String {
        let v = Fmt.number(q.value, q.decimals ?? 2)
        return q.unit == "$" ? "$" + v : v + (q.unit == "%" ? "%" : "")
    }
    private var change: String {
        guard let c = q.change, c != 0 else { return "" }
        return (c > 0 ? "▲" : "▼") + Fmt.number(abs(c), 2)
    }
}

/// 축이 없는 작은 선 그림
struct Spark: View {
    let points: [Double]
    let color: Color
    var body: some View {
        GeometryReader { g in
            let lo = points.min() ?? 0, span = max((points.max() ?? 1) - lo, .leastNonzeroMagnitude)
            Path { p in
                for (i, v) in points.enumerated() {
                    let at = CGPoint(x: g.size.width * Double(i) / Double(points.count - 1), y: g.size.height * (1 - (v - lo) / span))
                    if i == 0 { p.move(to: at) } else { p.addLine(to: at) }
                }
            }
            .stroke(color, style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}
