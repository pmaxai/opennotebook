import XCTest
@testable import OpenNotebook

final class CutGestureEvaluatorTests: XCTestCase {
    private let evaluator = CutGestureEvaluator(minimumHorizontalFraction: 0.5, maximumVerticalDrift: 70)

    func testCommitsWhenHorizontalSwipeReachesThreshold() {
        XCTAssertTrue(evaluator.shouldCommitCut(translation: CGPoint(x: 210, y: 15), viewportWidth: 400))
        XCTAssertTrue(evaluator.shouldCommitCut(translation: CGPoint(x: -205, y: -20), viewportWidth: 400))
    }

    func testDoesNotCommitWhenSwipeIsTooShort() {
        XCTAssertFalse(evaluator.shouldCommitCut(translation: CGPoint(x: 120, y: 5), viewportWidth: 400))
        XCTAssertEqual(evaluator.progress(translation: CGPoint(x: 100, y: 0), viewportWidth: 400), 0.5, accuracy: 0.001)
    }

    func testRejectsSwipeWithExcessiveVerticalDrift() {
        XCTAssertEqual(evaluator.progress(translation: CGPoint(x: 300, y: 95), viewportWidth: 400), 0)
        XCTAssertFalse(evaluator.shouldCommitCut(translation: CGPoint(x: 300, y: -85), viewportWidth: 400))
    }
}
