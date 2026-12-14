import SwiftUI
import XCTest
@testable import Truffle

/// The seasonal sky where a bar runs down one side of the display, as on a closed iPhone Duo.
final class SkyCoverTests: XCTestCase {
    /// A closed iPhone Duo: the display is 466 pt wide and the bar takes 84 pt of its right side. The
    /// outer camera sits in that strip, 400 to 437 pt across.
    private let display = CGSize(width: 466, height: 640)
    private let bar: CGFloat = 84
    private let camera = CGRect(x: 399.67, y: 29.33, width: 37, height: 37)

    private func scene(cover: SkyCover, size: CGSize? = nil) -> SeasonScene {
        SeasonScene(theme: SeasonCalendar.theme(season: .fall), density: 1, skyTop: 0, size: size ?? display,
                    time: 0, still: true, cover: cover)
    }

    func testTheMoonKeepsToTheOpenSkyBesideTheBar() {
        let sky = scene(cover: SkyCover(right: bar))
        let radius = SeasonScene.moonRadius(in: sky.openSky.size)
        let disc = CGRect(x: sky.moon.x - radius, y: sky.moon.y - radius, width: radius * 2, height: radius * 2)
        XCTAssertLessThanOrEqual(disc.maxX, display.width - bar, "the moon is clear of the bar")
        XCTAssertFalse(disc.intersects(camera), "and of the camera in it")
        XCTAssertEqual(sky.moon, SeasonScene.moonCenter(in: CGSize(width: display.width - bar, height: display.height), skyTop: 0),
                       "it sits where it does on a display as wide as the open sky")
    }

    func testDrawnToTheEdgeTheMoonWouldSitUnderTheCamera() {
        let sky = scene(cover: .none)
        let radius = SeasonScene.moonRadius(in: display)
        let disc = CGRect(x: sky.moon.x - radius, y: sky.moon.y - radius, width: radius * 2, height: radius * 2)
        XCTAssertTrue(disc.intersects(camera), "which is why the sky needs to know about the bar")
    }

    func testABarOnTheLeftMovesTheOpenSkyRight() {
        let sky = scene(cover: SkyCover(left: bar))
        let open = SeasonScene.moonCenter(in: CGSize(width: display.width - bar, height: display.height), skyTop: 0)
        XCTAssertEqual(sky.moon.x, open.x + bar)
        XCTAssertEqual(sky.moon.y, open.y)
    }

    func testWithNoBarTheSkyIsTheWholeCanvas() {
        let phone = CGSize(width: 402, height: 640)
        let sky = scene(cover: .none, size: phone)
        XCTAssertEqual(sky.openSky.size, phone)
        XCTAssertEqual(sky.moon, SeasonScene.moonCenter(in: phone, skyTop: 0))
    }

    func testTheOpenSkyKeepsItsOwnWidthClass() {
        // An open iPhone Duo: 951 pt across, wide with or without the bar.
        XCTAssertTrue(scene(cover: SkyCover(right: bar), size: CGSize(width: 951, height: 640)).openSky.isWide)
        // Closed, the open sky is a phone's.
        XCTAssertFalse(scene(cover: SkyCover(right: bar)).openSky.isWide)
        XCTAssertEqual(SkyCover(left: 300, right: 300).open(in: display).width, 0, "never negative")
    }

    func testTheBarKeepsItsSideInRightToLeftLanguages() {
        // The bar stays on the hardware's side, which a right-to-left layout calls leading.
        let leftToRight = SkyCover(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: bar), direction: .leftToRight)
        let rightToLeft = SkyCover(EdgeInsets(top: 0, leading: bar, bottom: 0, trailing: 0), direction: .rightToLeft)
        XCTAssertEqual(leftToRight, SkyCover(right: bar))
        XCTAssertEqual(rightToLeft, SkyCover(right: bar))
    }
}
