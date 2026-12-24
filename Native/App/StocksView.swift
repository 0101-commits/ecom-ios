import EcomNativeCore
import SwiftUI

struct StocksView: View {
    enum Rank: String, CaseIterable { case amount = "거래대금", up = "상승", down = "하락" }
    @State private var rank = Rank.amount
    @State private var q = ""
    @State private var list: StockList?
    @State private var listError: String?

    var body: some View {
        Loader(title: "종목", load: { try await Launch.api.domestic() }) { d in
            if q.isEmpty {
                Picker("순위", selection: $rank) { ForEach(Rank.allCases, id: \.self) { Text($0.rawValue) } }.pickerStyle(.segmented)
                switch rank {
                case .amount: table("거래대금 많은 종목", d.views.amount?.asOf, d.views.amount?.items)
                case .up: split(d.views.gainers)
                case .down: split(d.views.losers)
                }
            } else { found }
        }
        .searchable(text: $q, prompt: "종목 이름이나 코드")
        .task(id: q.isEmpty) {
            guard !q.isEmpty, list == nil else { return }
            do { list = try await Launch.api.stocks(); listError = nil } catch { listError = error.localizedDescription }
        }
    }

    @ViewBuilder private var found: some View {
        if let list {
            let rows = list.search(q)
            if rows.isEmpty { Text("찾은 종목이 없습니다").foregroundStyle(.secondary).card() } else {
                Block(title: "찾은 종목") {
                    ForEach(rows, id: \.code) { r in
                        // 종목 상세는 아직 웹에서 연다
                        if let url = EcomAPI.page("#/i/\(r.code)") {
                            Link(destination: url) {
                                HStack {
                                    VStack(alignment: .leading) { Text(r.name).foregroundStyle(.primary); Text(list.detail(r)).font(.caption).foregroundStyle(.secondary) }
                                    Spacer()
                                    Text(r.code).font(.subheadline).monospacedDigit().foregroundStyle(.secondary)
                                }
                                .frame(minHeight: 44)
                            }
                        }
                    }
                }
            }
        } else if let listError { Text(listError).card() } else { ProgressView().frame(maxWidth: .infinity) }
    }

    @ViewBuilder private func split(_ s: Domestic.Split?) -> some View {
        table("코스피", s?.asOf, s?.kospi)
        table("코스닥", s?.asOf, s?.kosdaq)
    }

    @ViewBuilder private func table(_ title: String, _ asOf: String?, _ items: [Stock]?) -> some View {
        Block(title: title, asOf: asOf) {
            if let items, !items.isEmpty {
                VStack(spacing: 0) {
                    ForEach(Array(items.enumerated()), id: \.element.id) { i, s in
                        HStack(spacing: 12) {
                            Text("\(i + 1)").foregroundStyle(.secondary).monospacedDigit().frame(width: 24, alignment: .leading)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(s.name).lineLimit(1)
                                if let a = s.amount { Text(Fmt.won(a)).font(.caption).foregroundStyle(.secondary) }
                            }
                            Spacer(minLength: 8)
                            VStack(alignment: .trailing, spacing: 2) {
                                Text(Fmt.number(s.price, 0) + "원").fontWeight(.semibold).monospacedDigit()
                                Text(Fmt.pct(s.chgPct)).font(.subheadline).monospacedDigit().foregroundStyle(Theme.move(s.chgPct))
                            }
                        }
                        .padding(.vertical, 7)
                        .accessibilityElement(children: .combine)
                        if i < items.count - 1 { Divider() }
                    }
                }
            } else { Text("아직 받은 순위가 없습니다").foregroundStyle(.secondary) }
        }
    }
}
