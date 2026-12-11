import XCTest
@testable import OpenNotebook

final class CanvasGrowthEngineTests: XCTestCase {
    private let engine = CanvasGrowthEngine()

    func testRequiredHeightRespectsMinimumBaseHeight() {
        let height = engine.requiredHeight(currentHeight: 500, viewportHeight: 700, contentMaxY: 100)
        XCTAssertGreaterThanOrEqual(height, 1200)
    }

    func testRequiredHeightExpandsWhenContentEntersBottomBuffer() {
        let initial: CGFloat = 1600
        let expanded = engine.requiredHeight(currentHeight: initial, viewportHeight: 800, contentMaxY: 1300)
        XCTAssertGreaterThan(expanded, initial)
        XCTAssertGreaterThanOrEqual(expanded, 1300 + engine.bottomBuffer)
    }

    func testRequiredHeightDoesNotShrinkExistingCanvas() {
        let height = engine.requiredHeight(currentHeight: 3200, viewportHeight: 800, contentMaxY: 400)
        XCTAssertEqual(height, 3200)
    }

    func testNormalizedPhotoRectStandardizesInvertedDrag() {
        let raw = CGRect(x: 300, y: 400, width: -150, height: -120)
        let normalized = engine.normalizedPhotoRect(from: raw, canvasWidth: 390, canvasHeight: 1600)
        XCTAssertEqual(normalized, CGRect(x: 150, y: 280, width: 150, height: 120))
    }

    func testNormalizedPhotoRectExpandsTinyTapToDefaultSize() {
        let tapRect = CGRect(x: 200, y: 300, width: 4, height: 4)
        let normalized = engine.normalizedPhotoRect(from: tapRect, canvasWidth: 390, canvasHeight: 1600)
        XCTAssertEqual(normalized.width, engine.defaultPhotoSize.width)
        XCTAssertEqual(normalized.height, engine.defaultPhotoSize.height)
        XCTAssertGreaterThanOrEqual(normalized.minX, engine.edgePadding)
        XCTAssertLessThanOrEqual(normalized.maxX, 390 - engine.edgePadding)
    }

    func testNormalizedPhotoRectClampsHorizontalOverflow() {
        let wide = CGRect(x: 320, y: 100, width: 250, height: 180)
        let normalized = engine.normalizedPhotoRect(from: wide, canvasWidth: 390, canvasHeight: 1600)
        XCTAssertLessThanOrEqual(normalized.maxX, 390 - engine.edgePadding)
        XCTAssertGreaterThanOrEqual(normalized.minX, engine.edgePadding)
    }
}
