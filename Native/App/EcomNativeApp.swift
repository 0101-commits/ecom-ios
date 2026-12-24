import EcomNativeCore
import SwiftUI

@main
struct EcomNativeApp: App {
    var body: some Scene { WindowGroup { MainTabs().tint(Theme.brand) } }
}

enum Tab: String { case market, stocks, news, alerts }

/// `-demo YES -screen news` 이면 견본 자료로 그 화면을 바로 연다(tools/shots.sh).
enum Launch {
    static let demo = UserDefaults.standard.bool(forKey: "demo")
    static let screen: String? = demo ? UserDefaults.standard.string(forKey: "screen") : nil
    static let api = demo ? EcomAPI.demo() : EcomAPI()
}

struct MainTabs: View {
    @State private var tab = Launch.screen.flatMap(Tab.init) ?? .market
    var body: some View {
        TabView(selection: $tab) {
            MarketView().tabItem { Label("시장", systemImage: "chart.line.uptrend.xyaxis") }.tag(Tab.market)
            StocksView().tabItem { Label("종목", systemImage: "list.number") }.tag(Tab.stocks)
            NewsView().tabItem { Label("뉴스", systemImage: "newspaper") }.tag(Tab.news)
            AlertsView().tabItem { Label("알림", systemImage: "bell") }.tag(Tab.alerts)
        }
    }
}

/// 받아 오는 중, 실패, 받은 뒤를 화면마다 똑같이 다룬다. 이미 받은 값이 있으면 실패해도 지우지 않는다.
struct Loader<T: Sendable, Content: View>: View {
    let title: String
    let load: () async throws -> T
    @ViewBuilder let content: (T) -> Content
    @State private var value: T?
    @State private var error: String?
    @Environment(\.scenePhase) private var phase

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    if let error {
                        VStack(alignment: .leading, spacing: 10) {
                            Text(error)
                            if value != nil { Text("아래는 마지막으로 받은 값입니다.").font(.footnote).foregroundStyle(.secondary) }
                            Button("다시 시도") { Task { await run() } }.fontWeight(.semibold)
                        }.card()
                    }
                    if let value { content(value) } else if error == nil { ProgressView().frame(maxWidth: .infinity, minHeight: 280) }
                }
                .padding(16)
            }
            .background(Theme.bg)
            .navigationTitle(title)
            .refreshable { await run() }
        }
        // 앱이 앞에 있을 때만 1분마다 새로 받는다
        .task(id: phase) {
            guard phase == .active else { return }
            while !Task.isCancelled {
                await run()
                try? await Task.sleep(for: .seconds(60))
            }
        }
    }

    private func run() async {
        do { value = try await load(); error = nil } catch is CancellationError {} catch { self.error = error.localizedDescription }
    }
}
