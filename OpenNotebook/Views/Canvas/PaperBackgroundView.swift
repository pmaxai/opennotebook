import UIKit

final class PassthroughContainerView: UIView {
    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard isUserInteractionEnabled, !isHidden, alpha > 0.01 else { return nil }
        for subview in subviews.reversed() {
            let converted = convert(point, to: subview)
            if let hit = subview.hitTest(converted, with: event) {
                return hit
            }
        }
        return nil
    }
}

final class PaperBackgroundView: UIView {
    private let marginLineLayer = CALayer()
    private let dotPatternColor: UIColor

    override init(frame: CGRect) {
        self.dotPatternColor = PaperBackgroundView.makeDotGridPatternColor()
        super.init(frame: frame)
        backgroundColor = dotPatternColor
        isUserInteractionEnabled = false

        marginLineLayer.backgroundColor = UIColor(red: 0.86, green: 0.45, blue: 0.40, alpha: 0.24).cgColor
        layer.addSublayer(marginLineLayer)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let marginX: CGFloat = bounds.width > 600 ? 56 : 30
        marginLineLayer.frame = CGRect(x: marginX, y: 0, width: 1, height: bounds.height)
        CATransaction.commit()
    }

    private static func makeDotGridPatternColor() -> UIColor {
        let tileSize = CGSize(width: 28, height: 28)
        let renderer = UIGraphicsImageRenderer(size: tileSize)
        let tile = renderer.image { context in
            let cg = context.cgContext
            UIColor(red: 0.992, green: 0.988, blue: 0.976, alpha: 1.0).setFill()
            cg.fill(CGRect(origin: .zero, size: tileSize))

            UIColor(red: 0.55, green: 0.53, blue: 0.48, alpha: 0.16).setFill()
            let dotRect = CGRect(x: 13, y: 13, width: 2, height: 2)
            cg.fillEllipse(in: dotRect)
        }
        return UIColor(patternImage: tile)
    }
}
