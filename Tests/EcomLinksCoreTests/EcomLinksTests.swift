import Foundation
import XCTest
@testable import EcomLinksCore

/// 앱 주소(ecomapp://open?r=…)는 다른 앱이나 웹 화면도 부를 수 있다. 무엇이 와도 ecom 사이트 안에서만 열려야 한다.
final class EcomLinksTests: XCTestCase {

    private func open(_ route: String) -> URL {
        EcomLinks.siteURL(fromDeepLink: EcomLinks.deepLink(route: route))
    }

    func testRoutesInsideTheSite() {
        XCTAssertEqual(open("#/i/sox").absoluteString, "https://ecom-terminal.pages.dev/#/i/sox")
        XCTAssertEqual(open("/?p=market").absoluteString, "https://ecom-terminal.pages.dev/?p=market")
        XCTAssertEqual(open("").absoluteString, "https://ecom-terminal.pages.dev/")
    }

    func testOutsideAddressesNeverLeaveTheSite() {
        let outside = ["https://evil.example", "http://ecom-terminal.pages.dev/", "//evil.example", "/\\evil.example", "\\\\evil.example",
                       "/%2F/evil.example", "%2F%2Fevil.example", "data:text/html,x", "javascript:alert(1)", "file:///etc/passwd",
                       "@evil.example", ".evil.example", ":80@evil.example", "#@evil.example", "#//evil.example", "%00", "a b", "한글"]
        for route in outside {
            let url = open(route)
            XCTAssertEqual(url.scheme, "https", route)
            XCTAssertEqual(url.host, "ecom-terminal.pages.dev", route)
            XCTAssertNil(url.user, route)
            XCTAssertNil(url.port, route)
        }
    }

    func testOtherAddressFormsFallBackToTheHomePage() {
        for text in ["https://evil.example/?r=%23/i/sox", "other://open?r=%23/i/sox", "ecomapp://open", "ecomapp:open?x=1"] {
            XCTAssertEqual(EcomLinks.siteURL(fromDeepLink: URL(string: text)!), EcomLinks.site, text)
        }
    }

    func testSiteCheck() {
        XCTAssertTrue(EcomLinks.isSite(URL(string: "https://ecom-terminal.pages.dev/x")))
        for text in ["http://ecom-terminal.pages.dev/", "https://ecom-terminal.pages.dev.evil.example/",
                     "https://evil.example/ecom-terminal.pages.dev", "https://ecom-terminal.pages.dev@evil.example/", "about:blank"] {
            XCTAssertFalse(EcomLinks.isSite(URL(string: text)), text)
        }
        XCTAssertFalse(EcomLinks.isSite(nil))
    }
}
