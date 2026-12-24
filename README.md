# ECOM 아이폰 앱 (파일럿)

[ecom](https://ecom-terminal.pages.dev/) 화면을 그대로 띄우는 아이폰 앱과 홈 화면 · 잠금 화면 시세 위젯.

- 위젯: 코스피 · 코스닥 · 원·달러 · S&P 500 · 나스닥 · 오늘 경보 · 주의
- 위젯을 누르면 앱이 열리고, 신호 줄을 누르면 그 알림의 화면으로 간다
- 위젯은 화면과 같은 홈 묶음(`bundles/home.json`, 약 22KB)을 받는다. 머리 줄은 받은 시각이 아니라 값의 날짜다 — 장이 닫힌 날은 「휴장 · 12/11 마감」, 머리 줄과 다른 날의 값은 칸에 「12/14 마감」을 단다

## 받기

[최신 빌드](../../releases/tag/latest)의 `Ecom.ipa` — 서명이 없는 파일이라 폰에 넣을 때 Apple ID 로 서명한다.

SideStore 앱 목록 주소(새 빌드가 나오면 폰에서 바로 업데이트):

```
https://github.com/0101-commits/ecom-ios/releases/download/latest/source.json
```

## 만드는 법

Mac 없이 GitHub 의 클라우드 Mac 이 만든다(`.github/workflows/build.yml`). `main` 에 올리면 10분 안에 새 `Ecom.ipa` 가 릴리스에 올라간다.

위젯 규칙(묶음 읽기 · 날짜 꼬리표 · 갱신 시각, `Widget/MarketModel.swift`)은 `swift test` 로 시험한다 — Mac 이 없어도 Linux 에서 돈다. 빌드 전에 build.yml 이, PR 에서는 `.github/workflows/tests.yml` 이 돌린다.

## 알아 둘 것

- 무료 Apple ID 로 서명하면 7일마다 다시 서명해야 한다.
- 폰 알림은 지금처럼 홈 화면 웹앱이 맡는다. 앱 안 화면에서는 웹 알림이 오지 않는다.

## Swift 로 새로 만드는 앱

`Native/` 폴더에 있습니다. 맥에서 여는 법은 [Native/README.md](Native/README.md).
