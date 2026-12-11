import UIKit

final class TextBlockItemView: UIView, UITextViewDelegate {
    let blockID: UUID
    private(set) var block: TextBlock

    var onSelect: ((UUID) -> Void)?
    var onChanged: ((TextBlock) -> Void)?
    var onDidEndEditing: ((UUID) -> Void)?
    var onDelete: ((UUID) -> Void)?

    private let textView = UITextView()
    private let borderLayer = CAShapeLayer()
    private let headerBar = UIView()
    private let dragDotsView = UIImageView()
    private let fontButton = UIButton(type: .system)
    private let deleteButton = UIButton(type: .system)
    private let widthResizeHandle = UIView()

    private var initialPanFrame: CGRect = .zero
    private var initialResizeFrame: CGRect = .zero
    private var isApplyingModel = false

    var isSelectedBlock: Bool = false {
        didSet {
            updateChromeVisibility()
        }
    }

    var isEditingText: Bool {
        textView.isFirstResponder
    }

    init(block: TextBlock) {
        self.blockID = block.id
        self.block = block
        super.init(frame: block.frame.cgRect)
        setupViews()
        apply(block: block)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupViews() {
        clipsToBounds = false
        backgroundColor = .clear

        textView.backgroundColor = .clear
        textView.isScrollEnabled = false
        textView.textColor = UIColor(white: 0.12, alpha: 1.0)
        textView.tintColor = UIColor(red: 0.11, green: 0.22, blue: 0.38, alpha: 1.0)
        textView.textContainerInset = UIEdgeInsets(top: 6, left: 6, bottom: 6, right: 6)
        textView.delegate = self
        addSubview(textView)

        borderLayer.fillColor = UIColor.white.withAlphaComponent(0.45).cgColor
        borderLayer.strokeColor = UIColor(red: 0.11, green: 0.22, blue: 0.38, alpha: 0.65).cgColor
        borderLayer.lineWidth = 1.5
        borderLayer.lineDashPattern = [5, 3]
        borderLayer.isHidden = true
        layer.insertSublayer(borderLayer, at: 0)

        // Header drag & action bar
        headerBar.backgroundColor = UIColor.systemBackground.withAlphaComponent(0.96)
        headerBar.layer.cornerRadius = 13
        headerBar.layer.shadowColor = UIColor.black.cgColor
        headerBar.layer.shadowOpacity = 0.14
        headerBar.layer.shadowRadius = 4
        headerBar.layer.shadowOffset = CGSize(width: 0, height: 1)
        headerBar.isHidden = true

        dragDotsView.image = UIImage(systemName: "line.3.horizontal")
        dragDotsView.tintColor = .secondaryLabel
        dragDotsView.contentMode = .scaleAspectFit
        headerBar.addSubview(dragDotsView)

        fontButton.titleLabel?.font = .systemFont(ofSize: 12, weight: .bold)
        fontButton.tintColor = UIColor(red: 0.11, green: 0.22, blue: 0.38, alpha: 1.0)
        fontButton.addTarget(self, action: #selector(handleCycleFont), for: .touchUpInside)
        headerBar.addSubview(fontButton)

        deleteButton.setImage(UIImage(systemName: "trash"), for: .normal)
        deleteButton.tintColor = .systemRed
        deleteButton.addTarget(self, action: #selector(handleDelete), for: .touchUpInside)
        headerBar.addSubview(deleteButton)

        let movePan = UIPanGestureRecognizer(target: self, action: #selector(handleMovePan(_:)))
        headerBar.addGestureRecognizer(movePan)
        addSubview(headerBar)

        // Right-edge width resize knob
        widthResizeHandle.backgroundColor = UIColor(red: 0.11, green: 0.22, blue: 0.38, alpha: 1.0)
        widthResizeHandle.layer.cornerRadius = 5
        widthResizeHandle.layer.borderColor = UIColor.white.cgColor
        widthResizeHandle.layer.borderWidth = 1.5
        widthResizeHandle.isHidden = true

        let widthPan = UIPanGestureRecognizer(target: self, action: #selector(handleWidthResizePan(_:)))
        widthResizeHandle.addGestureRecognizer(widthPan)
        addSubview(widthResizeHandle)
    }

    func apply(block: TextBlock) {
        isApplyingModel = true
        self.block = block
        if textView.text != block.text {
            textView.text = block.text
        }
        let weight: UIFont.Weight = block.fontStyle.isBold ? .semibold : .regular
        textView.font = UIFont.systemFont(ofSize: block.fontStyle.pointSize, weight: weight)
        fontButton.setTitle(block.fontStyle.shortLabel, for: .normal)

        if !textView.isFirstResponder {
            frame = block.frame.cgRect
        } else {
            let neededHeight = measuredHeight(forWidth: frame.width)
            if abs(neededHeight - frame.height) > 2 {
                frame.size.height = neededHeight
            }
        }
        isApplyingModel = false
        setNeedsLayout()
    }

    func beginEditing() {
        isSelectedBlock = true
        textView.becomeFirstResponder()
    }

    func endEditing() {
        textView.resignFirstResponder()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        textView.frame = bounds
        borderLayer.path = UIBezierPath(roundedRect: bounds, cornerRadius: 8).cgPath

        let barWidth: CGFloat = 112
        let barHeight: CGFloat = 26
        let barY: CGFloat = frame.minY > 36 ? -(barHeight + 5) : bounds.height + 5
        headerBar.frame = CGRect(x: 0, y: barY, width: barWidth, height: barHeight)

        dragDotsView.frame = CGRect(x: 10, y: 6, width: 18, height: 14)
        fontButton.frame = CGRect(x: 36, y: 2, width: 32, height: 22)
        deleteButton.frame = CGRect(x: 74, y: 2, width: 30, height: 22)

        widthResizeHandle.frame = CGRect(
            x: bounds.width - 5,
            y: (bounds.height - 28) / 2,
            width: 10,
            height: 28
        )
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard isUserInteractionEnabled, !isHidden else { return nil }
        if !headerBar.isHidden {
            let headerPoint = convert(point, to: headerBar)
            if let hit = headerBar.hitTest(headerPoint, with: event) {
                return hit
            }
        }
        if !widthResizeHandle.isHidden {
            let expanded = widthResizeHandle.frame.insetBy(dx: -12, dy: -10)
            if expanded.contains(point) {
                return widthResizeHandle
            }
        }
        return super.hitTest(point, with: event)
    }

    private func updateChromeVisibility() {
        let show = isSelectedBlock || textView.isFirstResponder
        borderLayer.isHidden = !show
        headerBar.isHidden = !show
        widthResizeHandle.isHidden = !show
    }

    private func measuredHeight(forWidth width: CGFloat) -> CGFloat {
        let fitted = textView.sizeThatFits(CGSize(width: max(width, 100), height: .greatestFiniteMagnitude))
        return max(44, ceil(fitted.height) + 4)
    }

    // MARK: - UITextViewDelegate

    func textViewDidBeginEditing(_ textView: UITextView) {
        isSelectedBlock = true
        onSelect?(blockID)
        updateChromeVisibility()
    }

    func textViewDidChange(_ textView: UITextView) {
        guard !isApplyingModel else { return }
        let newHeight = measuredHeight(forWidth: frame.width)
        if abs(newHeight - frame.height) > 1 {
            frame.size.height = newHeight
        }
        var updated = block
        updated.text = textView.text ?? ""
        updated.frame = CodableRect(frame)
        block = updated
        onChanged?(updated)
    }

    func textViewDidEndEditing(_ textView: UITextView) {
        updateChromeVisibility()
        onDidEndEditing?(blockID)
    }

    // MARK: - Actions

    @objc private func handleCycleFont() {
        var updated = block
        updated.fontStyle = block.fontStyle.next
        let weight: UIFont.Weight = updated.fontStyle.isBold ? .semibold : .regular
        textView.font = UIFont.systemFont(ofSize: updated.fontStyle.pointSize, weight: weight)
        fontButton.setTitle(updated.fontStyle.shortLabel, for: .normal)

        frame.size.height = measuredHeight(forWidth: frame.width)
        updated.frame = CodableRect(frame)
        block = updated
        onChanged?(updated)
    }

    @objc private func handleDelete() {
        textView.resignFirstResponder()
        onDelete?(blockID)
    }

    @objc private func handleMovePan(_ gesture: UIPanGestureRecognizer) {
        guard let superview else { return }
        switch gesture.state {
        case .began:
            initialPanFrame = frame
            onSelect?(blockID)
        case .changed:
            let delta = gesture.translation(in: superview)
            var next = initialPanFrame
            next.origin.x = min(max(initialPanFrame.origin.x + delta.x, 8), max(8, superview.bounds.width - next.width - 8))
            next.origin.y = max(initialPanFrame.origin.y + delta.y, 12)
            frame = next.integral
        case .ended, .cancelled:
            var updated = block
            updated.frame = CodableRect(frame)
            block = updated
            onChanged?(updated)
        default:
            break
        }
    }

    @objc private func handleWidthResizePan(_ gesture: UIPanGestureRecognizer) {
        guard let superview else { return }
        switch gesture.state {
        case .began:
            initialResizeFrame = frame
        case .changed:
            let delta = gesture.translation(in: superview)
            let maxWidth = max(120, superview.bounds.width - initialResizeFrame.origin.x - 12)
            let newWidth = min(max(initialResizeFrame.width + delta.x, 110), maxWidth)
            let newHeight = measuredHeight(forWidth: newWidth)
            frame = CGRect(
                x: initialResizeFrame.origin.x,
                y: initialResizeFrame.origin.y,
                width: newWidth,
                height: newHeight
            ).integral
        case .ended, .cancelled:
            var updated = block
            updated.frame = CodableRect(frame)
            block = updated
            onChanged?(updated)
        default:
            break
        }
    }
}
