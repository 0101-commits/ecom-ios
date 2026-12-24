# ECOM 아이폰 앱, 이어 만드는 규칙

- 화면은 모두 Swift(SwiftUI, iOS 17 이상)로 만든다. 웹 화면을 띄우지 않는다(2026-12-24 사용자 결정).
- `Core/` = 서버 연결, 자료 모양, 규칙(화면 없음). `App/` = 화면. 규칙을 새로 넣으면 Core 에 두고 시험을 붙인다.
- `.xcodeproj` 는 저장소에 없다. 파일을 더하거나 `project.yml` 을 고치면 `./setup.sh` 를 다시 한다.
- 확인: `(cd Core && swift test)` → `tools/shots.sh` (견본 자료로 화면마다 촬영) → `shots/*.png` 를 눈으로 본다. 화면을 더하면 `Tab` 이나 `Launch.screen` 과 `tools/shots.sh` 의 목록에도 더한다.
- GitHub 의 iOS 검사도 같은 일을 한다. 촬영한 화면은 작업 결과 `ios-shots` 에 있다.
- 무료 Apple ID 로 서명한다. 푸시 알림(aps-environment), Associated Domains 는 넣지 않는다. 넣으면 설치가 안 된다.
- 화면 글은 우리말, 나열은 쉼표(가운뎃점 안 씀), 바탕은 밝게만.

## ECOM 규칙

- 저장소 맨 위(`App/`, `Widget/`)는 폰에 이미 깔린 앱(웹 화면과 위젯)이다. main 에 올리면 릴리스 `latest` 로 나가 폰의 SideStore 가 업데이트로 받는다. `Native/` 만 고치면 나가지 않는다. Native 가 웹 앱을 대신할 만큼 되면 사용자에게 묻고 바꾼다.
- 자료는 사이트의 공개 묶음 `https://ecom-terminal.pages.dev/bundles/*.json`, 알림은 `events/latest.json`. 만드는 곳은 economic-site 저장소의 `scripts/build_bundles.py`. 앱에서 값을 다시 셈하지 않는다.
- 값 옆에는 언제 것인지(`asOf`)를 보인다. 늦은 값(`state` 가 stale, kept)은 「지연」이라 적는다. 없는 값은 0 이 아니라 「–」.
- 오르면 빨강, 내리면 파랑. 이름은 묶음의 `short` 를 쓴다.
- 기사와 알림의 주소는 바깥에서 온 값이다. `Headline.link`, `EcomAPI.page` 로만 연다.
- 묶음 모양이 바뀌면 `node Native/tools/fixtures.mjs`.

## 화면

웹 원본은 economic-site 저장소의 `js/app1.js` ~ `app6.js`, `index.html`.

| 웹 | 상태 | 자료 | Swift |
|---|---|---|---|
| 홈 | 요약, 코스피 그림, 지표, 투자자, 일정 됨. 업종, 심리 지표 남음 | home | MarketView |
| 국내 순위 | 거래대금, 상승, 하락 됨. 시총, 거래량, 52주, 업종, ETF, 등락 수, 거래 정지 남음 | market-domestic | StocksView |
| 해외 | 세계 지수 됨. 비교 그림, 공포와 탐욕, VIX, 미국 금리 곡선 남음 | market-global | MarketView |
| 뉴스 | 됨 | news | NewsView |
| 알림 | 경보, 주의 목록 됨. 조건 설정과 받는 곳 남음 | events/latest | AlertsView |
| 지표, 종목 상세(`#/i/…`) | 남음. 지금은 웹으로 연다 | registry 의 seriesPath 와 data.json | |
| 원자재, 환율과 금리, 수급, 거시, 부동산 | 남음 | market-commodities, -fxrates, -flows, -macro, -realestate | |
| 렌즈 | 남음 | lens | |
| 관심 종목, 설정 | 남음 | | |
| 위젯 | 맨 위 `Widget/` 것을 옮기면 됨. PR 1(관심 종목 위젯), PR 2(다시 불러오기 단추)는 폰 확인 전이라 병합 안 함 | home | |

다음 차례: 1) 지표와 종목 상세 2) 관심 종목 3) 나머지 시장 묶음 4) 위젯 옮기기 5) 렌즈.
