import EcomNativeCore
import SwiftUI

struct NewsView: View {
    /// 사이트와 같은 차례. 여기 없는 주제는 뒤에 붙인다.
    private static let order = ["주식", "채권", "외환", "원자재", "원유", "귀금속", "비철금속"]
    var body: some View {
        Loader(title: "뉴스", load: { try await Launch.api.news() }) { n in
            let keys = n.topics.keys.sorted { a, b in
                (Self.order.firstIndex(of: a) ?? 99, a) < (Self.order.firstIndex(of: b) ?? 99, b)
            }
            ForEach(keys, id: \.self) { k in
                if let items = n.topics[k], !items.isEmpty {
                    Block(title: k) {
                        ForEach(items) { h in
                            if let url = h.link {
                                // Link 안에서는 .primary 도 강조색으로 물들어 글씨색을 직접 정한다
                                Link(destination: url) {
                                    VStack(alignment: .leading, spacing: 4) {
                                        Text(h.title).foregroundStyle(Color(.label)).multilineTextAlignment(.leading)
                                        Text([h.source, Fmt.asOf(h.at)].compactMap { $0 }.joined(separator: ", ")).font(.caption).foregroundStyle(Color(.secondaryLabel))
                                    }
                                    .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}

struct AlertsView: View {
    var body: some View {
        Loader(title: "알림", load: { try await Launch.api.alerts() }) { list in
            if list.isEmpty { Text("최근 7일 동안 경보와 주의가 없습니다").foregroundStyle(.secondary).card() }
            ForEach(list) { a in
                VStack(alignment: .leading, spacing: 6) {
                    HStack {
                        Text(a.level == "alarm" ? "경보" : "주의")
                            .font(.caption.bold())
                            .padding(.horizontal, 8).padding(.vertical, 3)
                            .foregroundStyle(a.level == "alarm" ? Theme.up : Color(hex: 0x8A5C00))
                            .background(a.level == "alarm" ? Color(hex: 0xFDEFEC) : Color(hex: 0xFFF6E0), in: Capsule())
                        Spacer()
                        Text(Fmt.asOf(a.ts)).font(.caption).foregroundStyle(.secondary)
                    }
                    Text(a.title).font(.headline)
                    if let w = a.why, !w.isEmpty { Text(w).font(.subheadline).foregroundStyle(.secondary) }
                    if let url = EcomAPI.page(a.url) { Link("웹에서 자세히 보기", destination: url).font(.subheadline) }
                }
                .card()
            }
        }
    }
}
