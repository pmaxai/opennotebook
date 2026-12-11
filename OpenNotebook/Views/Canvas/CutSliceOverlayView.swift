import UIKit

final class CutSliceOverlayView: UIView {
    private let dashedLineLayer = CAShapeLayer()
    private let scissorsBadge = UIImageView()

    override init(frame: CGRect) {
        super.init(frame: frame)
        isUserInteractionEnabled = false
        backgroundColor = .clear

        dashedLineLayer.strokeColor = UIColor(red: 0.90, green: 0.32, blue: 0.22, alpha: 0.95).cgColor
        dashedLineLayer.lineWidth = 2.5
        dashedLineLayer.lineDashPattern = [10, 6]
        dashedLineLayer.fillColor = UIColor.clear.cgColor
        layer.addSublayer(dashedLineLayer)

        scissorsBadge.image = UIImage(systemName: "scissors.circle.fill")
        scissorsBadge.tintColor = UIColor(red: 0.90, green: 0.32, blue: 0.22, alpha: 1.0)
        scissorsBadge.backgroundColor = .white
        scissorsBadge.layer.cornerRadius = 18
        scissorsBadge.isHidden = true
        addSubview(scissorsBadge)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func updateSlice(yPosition: CGFloat, progress: CGFloat, leftToRight: Bool) {
        let clamped = min(max(progress, 0), 1)
        guard clamped > 0.04 else {
            reset()
            return
        }

        let startX: CGFloat = leftToRight ? 0 : bounds.width
        let endX: CGFloat = leftToRight ? bounds.width * clamped : bounds.width * (1 - clamped)

        let path = UIBezierPath()
        path.move(to: CGPoint(x: startX, y: yPosition))
        path.addLine(to: CGPoint(x: endX, y: yPosition))

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        dashedLineLayer.path = path.cgPath
        CATransaction.commit()

        scissorsBadge.isHidden = false
        scissorsBadge.frame = CGRect(x: endX - 18, y: yPosition - 18, width: 36, height: 36)
        scissorsBadge.transform = leftToRight ? .identity : CGAffineTransform(scaleX: -1, y: 1)
    }

    func reset() {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        dashedLineLayer.path = nil
        CATransaction.commit()
        scissorsBadge.isHidden = true
    }

    func playAnimatedCut(completion: @escaping () -> Void) {
        let yPos = bounds.height * 0.48
        let path = UIBezierPath()
        path.move(to: CGPoint(x: 0, y: yPos))
        path.addLine(to: CGPoint(x: bounds.width, y: yPos))

        dashedLineLayer.path = path.cgPath
        dashedLineLayer.strokeEnd = 0

        scissorsBadge.isHidden = false
        scissorsBadge.transform = .identity
        scissorsBadge.frame = CGRect(x: -18, y: yPos - 18, width: 36, height: 36)

        let strokeAnim = CABasicAnimation(keyPath: "strokeEnd")
        strokeAnim.fromValue = 0
        strokeAnim.toValue = 1
        strokeAnim.duration = 0.28
        strokeAnim.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        dashedLineLayer.strokeEnd = 1
        dashedLineLayer.add(strokeAnim, forKey: "cutStroke")

        UIView.animate(withDuration: 0.28, delay: 0, options: [.curveEaseInOut]) {
            self.scissorsBadge.frame = CGRect(x: self.bounds.width - 18, y: yPos - 18, width: 36, height: 36)
        } completion: { _ in
            UIView.animate(withDuration: 0.14) {
                self.alpha = 0
            } completion: { _ in
                self.reset()
                self.alpha = 1
                completion()
            }
        }
    }
}
