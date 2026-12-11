import CoreGraphics
import Foundation

struct CutGestureEvaluator: Sendable {
    let minimumHorizontalFraction: CGFloat
    let maximumVerticalDrift: CGFloat

    init(
        minimumHorizontalFraction: CGFloat = 0.50,
        maximumVerticalDrift: CGFloat = 75
    ) {
        self.minimumHorizontalFraction = minimumHorizontalFraction
        self.maximumVerticalDrift = maximumVerticalDrift
    }

    func progress(translation: CGPoint, viewportWidth: CGFloat) -> CGFloat {
        let safeWidth = max(viewportWidth, 200)
        guard abs(translation.y) <= maximumVerticalDrift else {
            return 0
        }
        let threshold = safeWidth * minimumHorizontalFraction
        guard threshold > 0 else { return 0 }
        return min(max(abs(translation.x) / threshold, 0), 1)
    }

    func shouldCommitCut(translation: CGPoint, viewportWidth: CGFloat) -> Bool {
        progress(translation: translation, viewportWidth: viewportWidth) >= 1.0
    }
}
