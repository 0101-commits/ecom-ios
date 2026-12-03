import Foundation

/// 앱(웹 화면의 관심 목록) → 위젯으로 넘기는 저장 칸(App Group).
///
/// 무료 Apple ID 로 다시 서명하는 도구(SideStore · AltStore)는 App Group 이름 뒤에 팀 표식을 붙여 바꾼다.
/// 그래서 이름을 하나로 박지 않고, 서명 도구가 Info.plist 에 적어 두는 `ALTAppGroups`(앱 · 위젯 각자 · 앱 쪽)와
/// 원래 이름을 차례로 대 보고 실제로 열리는 칸을 쓴다. 하나도 안 열리면 nil — 위젯은 「종목 코드」 설정으로만 동작한다.
enum WatchShare {
    static let baseGroup = "group.com.ecom0101.terminal"
    static let widgetKind = "EcomWatch"
    private static let key = "ecom.watch.v1"

    struct Group: Codable, Hashable {
        let name: String
        let ids: [String]
    }

    struct Payload: Codable, Hashable {
        let watch: [String]
        let groups: [Group]
        let savedAt: Date
    }

    /// 대 볼 App Group 이름 — 서명 도구가 적어 둔 것 먼저, 마지막에 원래 이름.
    static func candidates() -> [String] {
        var bundles = [Bundle.main]
        // 위젯(…/Ecom.app/PlugIns/EcomWidget.appex)이면 감싼 앱의 Info.plist 도 본다.
        let up = Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent()
        if up.pathExtension == "app", let app = Bundle(url: up) { bundles.append(app) }
        var out: [String] = []
        for b in bundles {
            for g in (b.object(forInfoDictionaryKey: "ALTAppGroups") as? [String]) ?? [] where !out.contains(g) {
                out.append(g)
            }
        }
        if !out.contains(baseGroup) { out.append(baseGroup) }
        return out
    }

    /// 실제로 열리는 첫 칸. 서명에 App Group 이 없으면 containerURL 이 nil 이다.
    static func defaults() -> UserDefaults? {
        for g in candidates() where FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: g) != nil {
            if let d = UserDefaults(suiteName: g) { return d }
        }
        return nil
    }

    @discardableResult
    static func save(_ p: Payload) -> Bool {
        guard let d = defaults(), let data = try? JSONEncoder().encode(p) else { return false }
        d.set(data, forKey: key)
        return true
    }

    static func load() -> Payload? {
        guard let data = defaults()?.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(Payload.self, from: data)
    }

    /// 종목 id 만(국내 6자리 · 미국 티커 — 사이트 remote.ts watchKind 와 같은 규칙). 지표(kospi · usdkrw …)는 뺀다.
    static func isStock(_ id: String) -> Bool {
        id.range(of: #"^\d[0-9A-Z]{5}$"#, options: .regularExpression) != nil
            || id.range(of: #"^[A-Z][A-Z0-9]{0,5}([.-][A-Z0-9]{1,2})?$"#, options: .regularExpression) != nil
    }

    static func isKR(_ id: String) -> Bool {
        id.range(of: #"^\d[0-9A-Z]{5}$"#, options: .regularExpression) != nil
    }

    /// 웹 화면에서 관심 목록 · 그룹을 읽는 글(사람마다 갈린 저장 이름 — 사이트 who.ts storeKey 와 같은 규칙).
    static let readScript = """
    (() => { try {
      const me = JSON.parse(localStorage.getItem('econMe_v1') || 'null');
      const sfx = me && me.role === 'member' && typeof me.uid === 'string' && me.uid ? ':' + me.uid : '';
      const w = JSON.parse(localStorage.getItem('econ_watch_v1' + sfx) || '[]');
      const g = JSON.parse(localStorage.getItem('econWatchGroups_v1' + sfx) || '[]');
      return JSON.stringify({ watch: Array.isArray(w) ? w.filter(x => typeof x === 'string') : [],
        groups: Array.isArray(g) ? g.filter(x => x && typeof x.name === 'string' && Array.isArray(x.ids))
          .map(x => ({ name: x.name, ids: x.ids.filter(i => typeof i === 'string') })) : [] });
    } catch (e) { return null } })()
    """
}
