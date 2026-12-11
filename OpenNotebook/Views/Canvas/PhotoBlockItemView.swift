import UIKit

final class PhotoBlockItemView: UIView {
    let blockID: UUID
    private(set) var block: PhotoBlock

    var onSelect: ((UUID) -> Void)?
    var onFrameChanged: ((PhotoBlock) -> Void)?
    var onToggleFillMode: ((UUID) -> Void)?
    var onDelete: ((UUID) -> Void)?

    private let imageView = UIImageView()
    private let borderLayer = CAShapeLayer()
    private let resizeHandle = UIView()
    private let actionBar = UIStackView()
    private let fillModeButton = UIButton(type: .system)
    private let deleteButton = UIButton(type: .system)

    private var initialPanFrame: CGRect = .zero
    private var initialResizeFrame: CGRect = .zero
    private var loadedFilename: String?

    var isSelectedBlock: Bool = false {
        didSet {
            updateSelectionAppearance()
        }
    }

    init(block: PhotoBlock, imageURL: URL) {
        self.blockID = block.id
        self.block = block
        super.init(frame: block.frame.cgRect)
        setupViews()
        apply(block: block, imageURL: imageURL)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupViews() {
        clipsToBounds = false
        backgroundColor = .clear

        imageView.clipsToBounds = true
        imageView.layer.cornerRadius = 8
        imageView.backgroundColor = UIColor(white: 0.94, alpha: 1.0)
        addSubview(imageView)

        borderLayer.fillColor = UIColor.clear.cgColor
        borderLayer.strokeColor = UIColor(red: 0.11, green: 0.22, blue: 0.38, alpha: 0.9).cgColor
        borderLayer.lineWidth = 2
        borderLayer.isHidden = true
        layer.addSublayer(borderLayer)

        // Resize corner handle
        resizeHandle.backgroundColor = UIColor(red: 0.11, green: 0.22, blue: 0.38, alpha: 1.0)
        resizeHandle.layer.cornerRadius = 12
        resizeHandle.layer.borderColor = UIColor.white.cgColor
        resizeHandle.layer.borderWidth = 2
        resizeHandle.layer.shadowColor = UIColor.black.cgColor
        resizeHandle.layer.shadowOpacity = 0.2
        resizeHandle.layer.shadowRadius = 3
        resizeHandle.layer.shadowOffset = CGSize(width: 0, height: 1)
        resizeHandle.isHidden = true

        let resizeIcon = UIImageView(image: UIImage(systemName: "arrow.up.left.and.arrow.down.right"))
        resizeIcon.tintColor = .white
        resizeIcon.contentMode = .scaleAspectFit
        resizeIcon.frame = CGRect(x: 5, y: 5, width: 14, height: 14)
        resizeHandle.addSubview(resizeIcon)
        addSubview(resizeHandle)

        // Floating action bar above top-right
        actionBar.axis = .horizontal
        actionBar.spacing = 6
        actionBar.alignment = .center
        actionBar.backgroundColor = UIColor.systemBackground.withAlphaComponent(0.95)
        actionBar.layer.cornerRadius = 14
        actionBar.layer.shadowColor = UIColor.black.cgColor
        actionBar.layer.shadowOpacity = 0.16
        actionBar.layer.shadowRadius = 6
        actionBar.layer.shadowOffset = CGSize(width: 0, height: 2)
        actionBar.layoutMargins = UIEdgeInsets(top: 4, left: 8, bottom: 4, right: 8)
        actionBar.isLayoutMarginsRelativeArrangement = true
        actionBar.isHidden = true

        fillModeButton.titleLabel?.font = .systemFont(ofSize: 12, weight: .semibold)
        fillModeButton.tintColor = UIColor(red: 0.11, green: 0.22, blue: 0.38, alpha: 1.0)
        fillModeButton.addTarget(self, action: #selector(handleToggleFill), for: .touchUpInside)

        deleteButton.setImage(UIImage(systemName: "trash"), for: .normal)
        deleteButton.tintColor = .systemRed
        deleteButton.addTarget(self, action: #selector(handleDelete), for: .touchUpInside)

        actionBar.addArrangedSubview(fillModeButton)
        actionBar.addArrangedSubview(deleteButton)
        addSubview(actionBar)

        let tap = UITapGestureRecognizer(target: self, action: #selector(handleTap))
        addGestureRecognizer(tap)

        let pan = UIPanGestureRecognizer(target: self, action: #selector(handleMovePan(_:)))
        addGestureRecognizer(pan)

        let resizePan = UIPanGestureRecognizer(target: self, action: #selector(handleResizePan(_:)))
        resizeHandle.addGestureRecognizer(resizePan)
    }

    func apply(block: PhotoBlock, imageURL: URL) {
        self.block = block
        frame = block.frame.cgRect
        imageView.contentMode = (block.contentMode == .fill) ? .scaleAspectFill : .scaleAspectFit
        fillModeButton.setTitle(block.contentMode.label, for: .normal)

        if loadedFilename != block.imageFilename {
            loadedFilename = block.imageFilename
            imageView.image = UIImage(contentsOfFile: imageURL.path)
        }
        setNeedsLayout()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        imageView.frame = bounds
        borderLayer.path = UIBezierPath(roundedRect: bounds.insetBy(dx: -1, dy: -1), cornerRadius: 9).cgPath
        resizeHandle.frame = CGRect(x: bounds.width - 12, y: bounds.height - 12, width: 24, height: 24)

        let barSize = actionBar.systemLayoutSizeFitting(UIView.layoutFittingCompressedSize)
        let barY: CGFloat = frame.minY > 44 ? -(barSize.height + 6) : 6
        actionBar.frame = CGRect(
            x: max(0, bounds.width - barSize.width),
            y: barY,
            width: barSize.width,
            height: barSize.height
        )
    }

    override func hitTest(_ point: CGPoint, with event: UIEvent?) -> UIView? {
        guard isUserInteractionEnabled, !isHidden else { return nil }
        if !resizeHandle.isHidden {
            let expandedHandle = resizeHandle.frame.insetBy(dx: -10, dy: -10)
            if expandedHandle.contains(point) {
                return resizeHandle
            }
        }
        if !actionBar.isHidden {
            let barPoint = convert(point, to: actionBar)
            if let barHit = actionBar.hitTest(barPoint, with: event) {
                return barHit
            }
        }
        return super.hitTest(point, with: event)
    }

    private func updateSelectionAppearance() {
        borderLayer.isHidden = !isSelectedBlock
        resizeHandle.isHidden = !isSelectedBlock
        actionBar.isHidden = !isSelectedBlock
    }

    @objc private func handleTap() {
        onSelect?(blockID)
    }

    @objc private func handleToggleFill() {
        onToggleFillMode?(blockID)
    }

    @objc private func handleDelete() {
        onDelete?(blockID)
    }

    @objc private func handleMovePan(_ gesture: UIPanGestureRecognizer) {
        guard isSelectedBlock, let superview else { return }
        switch gesture.state {
        case .began:
            initialPanFrame = frame
            onSelect?(blockID)
        case .changed:
            let delta = gesture.translation(in: superview)
            var next = initialPanFrame
            next.origin.x = min(max(initialPanFrame.origin.x + delta.x, 8), max(8, superview.bounds.width - next.width - 8))
            next.origin.y = max(initialPanFrame.origin.y + delta.y, 8)
            frame = next.integral
        case .ended, .cancelled:
            var updated = block
            updated.frame = CodableRect(frame)
            block = updated
            onFrameChanged?(updated)
        default:
            break
        }
    }

    @objc private func handleResizePan(_ gesture: UIPanGestureRecognizer) {
        guard let superview else { return }
        switch gesture.state {
        case .began:
            initialResizeFrame = frame
        case .changed:
            let delta = gesture.translation(in: superview)
            let maxWidth = max(80, superview.bounds.width - initialResizeFrame.origin.x - 8)
            let newWidth = min(max(initialResizeFrame.width + delta.x, 72), maxWidth)
            let newHeight = max(initialResizeFrame.height + delta.y, 72)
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
            onFrameChanged?(updated)
        default:
            break
        }
    }
}
