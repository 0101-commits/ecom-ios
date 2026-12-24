// swift-tools-version:5.9
// 위젯의 순수 규칙(묶음 읽기 · 기준일 꼬리표 · 갱신 시각)만 따로 시험한다: `swift test`.
// 앱 · 위젯 빌드는 project.yml(XcodeGen)이 맡는다 — 이 파일은 Xcode 빌드에 쓰이지 않는다.
import PackageDescription

let package = Package(
    name: "EcomWidgetCore",
    targets: [
        // 위젯의 나머지 파일은 SwiftUI · WidgetKit · 네트워크라 여기서 빼고, 순수 규칙 파일만 넣는다.
        .target(name: "EcomWidgetCore", path: "Widget",
                exclude: ["EcomWidget.swift", "MarketFeed.swift"],
                sources: ["MarketModel.swift"]),
        .testTarget(name: "EcomWidgetCoreTests", dependencies: ["EcomWidgetCore"],
                    path: "Tests/EcomWidgetCoreTests"),
    ]
)
