import AppKit
import XCTest
@testable import Search

@MainActor
final class DirectHomeTests: XCTestCase {
    override class func setUp() {
        TestWorld.enter()
        super.setUp()
    }

    private func withField(_ body: (Browser) throws -> Void) rethrows {
        _ = NSApplication.shared
        let browser = Browser(record: WindowRecord())
        let prefs = browser.prefs
        let old = prefs.directHome
        let saved = Store.settings.object(forKey: "field.directHome")
        defer {
            prefs.directHome = old
            Store.settings.set(saved, forKey: "field.directHome")
            browser.closeAll()
        }
        prefs.directHome = true
        try body(browser)
    }

    func testHomeAddresses() {
        withField { browser in
            for host in ["amazon.com", "youtube.com"] {
                for input in [host, host + "/", " " + host.uppercased() + " "] {
                    XCTAssertEqual(browser.destination(for: input)?.absoluteString, "https://www." + host + "/")
                }
                XCTAssertEqual(Address.url(from: host)?.host, host, "Other URL parsing stays literal")
            }
        }
    }

    func testFullySpecifiedAddressesAndOtherHostsStayLiteral() {
        withField { browser in
            for input in ["https://amazon.com", "http://amazon.com/", "www.amazon.com", "amazon.com:8443",
                          "amazon.com/dp/item", "amazon.com/?q=books", "amazon.com#top", "youtube.com/watch?v=abc",
                          "amazon.com?", "amazon.com/#", "youtube.com:443", "amazon.fr", "amazon.com.",
                          "youtube.com/results?search_query=books", "youtube.com//", "music.youtube.com",
                          "amazon.com.example.org", "notamazon.com", "github.com", "localhost:8012"] {
                XCTAssertEqual(browser.destination(for: input), Address.url(from: input) ?? browser.searchURL(for: input), input)
            }
            XCTAssertEqual(browser.destination(for: "amazon.com reviews"), browser.searchURL(for: "amazon.com reviews"))
        }
    }

    func testSiteSearchAndExplicitChoicesTakePriority() throws {
        try withField { browser in
            let site = SearchSite(name: "Test", host: "search.example", template: "https://search.example/?q=%s")
            browser.siteChip = site
            XCTAssertEqual(browser.destination(for: "amazon.com"), site.url(for: "amazon.com"))
            browser.siteChip = nil
            let known = try XCTUnwrap(browser.placeOffers(for: "youtub").offers.first { $0.kind == .known })
            XCTAssertEqual(known.url.host, "www.youtube.com")
            XCTAssertEqual(browser.placeOffers(for: "youtub").ending, "e.com")
        }
    }

    func testSwitchIsDiscoverableOptionalAndPersists() {
        withField { browser in
            XCTAssertTrue(SettingsIndex.lines(of: "search.keywords").contains { $0.id == "field.directHome" })
            XCTAssertTrue(SettingsIndex.find("redirect").contains { $0.id == "field.directHome" })
            XCTAssertTrue(Preferences().directHome)
            browser.prefs.directHome = false
            XCTAssertFalse(Preferences().directHome)
            XCTAssertEqual(browser.destination(for: "amazon.com"), Address.url(from: "amazon.com"))
            Store.settings.removeObject(forKey: "field.directHome")
            XCTAssertFalse(Preferences().directHome)
        }
    }
}
