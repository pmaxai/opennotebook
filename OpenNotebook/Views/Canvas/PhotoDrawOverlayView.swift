import UIKit

final class PhotoDrawOverlayView: UIView {
    var onFinishDrawingRect: ((CGRect) -> Void)?

    private let selectionLayer = CAShapeLayer()
    private let dimensionLabel = UILabel()
    private var dragStartPoint: CGPoint?
    private var currentRect: CGRect = .zero

    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = .clear
        isHidden = true

        selectionLayer.fillColor = UIColor(red: 0.11, green: 0.22, blue: 0.38, alpha: 0.12).cgColor
        selectionLayer.strokeColor = UIColor(red: 0.11, green: 0.22, blue: 0.38, alpha: 0.95).cgColor
        selectionLayer.lineWidth = 2
        selectionLayer.lineDashPattern = [7, 5]
        layer.addSublayer(selectionLayer)

        dimensionLabel.font = .monospacedDigitSystemFont(ofSize: 12, weight: .semibold)
        dimensionLabel.textColor = .white
        dimensionLabel.backgroundColor = UIColor(red: 0.11, green: 0.22, blue: 0.38, alpha: 0.9)
        dimensionLabel.textAlignment = .center
        dimensionLabel.layer.cornerRadius = 6
        dimensionLabel.clipsToBounds = true
        dimensionLabel.isHidden = true
        addSubview(dimensionLabel)

        let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
        pan.maximumNumberOfTouches = 1
        addGestureRecognizer(pan)

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap(_:)))
        addGestureRecognizer(tap)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    @objc private func handleTap(_ gesture: UITapGestureRecognizer) {
        let pt = gesture.location(in: self)
        let tinyRect = CGRect(x: pt.x, y: pt.y, width: 1, height: 1)
        onFinishDrawingRect?(tinyRect)
    }

    @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
        let point = gesture.location(in: self)
        switch gesture.state {
        case .began:
            dragStartPoint = point
            currentRect = CGRect(origin: point, size: .zero)
            updateSelectionVisuals()
        case .changed:
            guard let start = dragStartPoint else { return }
            currentRect = CGRect(
                x: min(start.x, point.x),
                y: min(start.y, point.y),
                width: abs(point.x - start.x),
                height: abs(point.y - start.y)
            )
            updateSelectionVisuals()
        case .ended:
            let finalRect = currentRect
            clearSelectionVisuals()
            onFinishDrawingRect?(finalRect)
        case .cancelled, .failed:
            clearSelectionVisuals()
        default:
            break
        }
    }

    private func updateSelectionVisuals() {
        let path = UIBezierPath(roundedRect: currentRect, cornerRadius: 8)
        selectionLayer.path = path.cgPath

        if currentRect.width > 36 && currentRect.height > 28 {
            dimensionLabel.text = " \(Int(currentRect.width)) × \(Int(currentRect.height)) "
            dimensionLabel.sizeToFit()
            let labelWidth = dimensionLabel.bounds.width + 12
            let labelHeight: CGFloat = 22
            dimensionLabel.frame = CGRect(
                x: currentRect.midX - labelWidth / 2,
                y: max(8, currentRect.minY - labelHeight - 6),
                width: labelWidth,
                height: labelHeight
            )
            dimensionLabel.isHidden = false
        } else {
            dimensionLabel.isHidden = true
        }
    }

    private func clearSelectionVisuals() {
        dragStartPoint = nil
        currentRect = .zero
        selectionLayer.path = nil
        dimensionLabel.isHidden = true
    }
}
