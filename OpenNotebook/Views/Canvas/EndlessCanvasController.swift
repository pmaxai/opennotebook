import PencilKit
import UIKit

@MainActor
final class CanvasActionBridge {
    var undo: (() -> Void)?
    var redo: (() -> Void)?
    var triggerAnimatedCut: (() -> Void)?
    var currentViewportHeight: (() -> CGFloat)?
}

@MainActor
final class EndlessCanvasController: UIViewController, PKCanvasViewDelegate, UIGestureRecognizerDelegate {
    let store: NotebookStore
    let actionBridge: CanvasActionBridge

    private let scrollView = UIScrollView()
    private let documentView = UIView()
    private let paperBackgroundView = PaperBackgroundView()
    private let photoContainerView = PassthroughContainerView()
    private let pkCanvasView = PKCanvasView()
    private let textContainerView = PassthroughContainerView()
    private let photoDrawOverlayView = PhotoDrawOverlayView()
    private let cutSliceOverlayView = CutSliceOverlayView()

    private let toolPicker = PKToolPicker()
    private let cutEvaluator = CutGestureEvaluator()
    private let impactFeedback = UIImpactFeedbackGenerator(style: .medium)

    private var photoItemViews: [UUID: PhotoBlockItemView] = [:]
    private var textItemViews: [UUID: TextBlockItemView] = [:]
    private var loadedRevision: Int = -1
    private var isApplyingExternalDrawing = false
    private var hasAppeared = false

    private var cutPanGesture: UIPanGestureRecognizer!
    private var blankTapGesture: UITapGestureRecognizer!
    private var cutStartY: CGFloat = 0

    init(store: NotebookStore, actionBridge: CanvasActionBridge) {
        self.store = store
        self.actionBridge = actionBridge
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = ThumbnailRenderer.paperBackgroundColor

        setupHierarchy()
        setupGestures()
        setupObservers()
        bindActionBridge()
        syncFromStore()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        hasAppeared = true
        updateToolModeConfiguration()
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        scrollView.frame = view.bounds
        cutSliceOverlayView.frame = view.bounds

        let width = max(view.bounds.width, 320)
        let requiredHeight = store.growthEngine.requiredHeight(
            currentHeight: CGFloat(store.currentDocument.metadata.canvasHeight),
            viewportHeight: view.bounds.height,
            contentMaxY: 0
        )
        let height = max(CGFloat(store.currentDocument.metadata.canvasHeight), requiredHeight)

        if abs(documentView.frame.width - width) > 0.5 || abs(documentView.frame.height - height) > 0.5 {
            documentView.frame = CGRect(x: 0, y: 0, width: width, height: height)
            scrollView.contentSize = documentView.frame.size
            paperBackgroundView.frame = documentView.bounds
            photoContainerView.frame = documentView.bounds
            pkCanvasView.frame = documentView.bounds
            textContainerView.frame = documentView.bounds
            photoDrawOverlayView.frame = documentView.bounds
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - Setup

    private func setupHierarchy() {
        scrollView.backgroundColor = ThumbnailRenderer.paperBackgroundColor
        scrollView.alwaysBounceVertical = true
        scrollView.showsVerticalScrollIndicator = true
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.keyboardDismissMode = .interactive
        view.addSubview(scrollView)

        documentView.backgroundColor = .clear
        scrollView.addSubview(documentView)

        documentView.addSubview(paperBackgroundView)
        documentView.addSubview(photoContainerView)

        pkCanvasView.backgroundColor = .clear
        pkCanvasView.isOpaque = false
        pkCanvasView.isScrollEnabled = false
        pkCanvasView.overrideUserInterfaceStyle = .light
        pkCanvasView.delegate = self
        pkCanvasView.tool = PKInkingTool(.pen, color: UIColor(red: 0.10, green: 0.14, blue: 0.24, alpha: 1.0), width: 3.5)
        documentView.addSubview(pkCanvasView)

        documentView.addSubview(textContainerView)

        photoDrawOverlayView.onFinishDrawingRect = { [weak self] rawRect in
            guard let self else { return }
            self.store.beginPhotoPlacement(rawRect: rawRect, canvasWidth: self.documentView.bounds.width)
        }
        documentView.addSubview(photoDrawOverlayView)

        view.addSubview(cutSliceOverlayView)
    }

    private func setupGestures() {
        blankTapGesture = UITapGestureRecognizer(target: self, action: #selector(handleBlankCanvasTap(_:)))
        blankTapGesture.cancelsTouchesInView = false
        blankTapGesture.delegate = self
        documentView.addGestureRecognizer(blankTapGesture)

        cutPanGesture = UIPanGestureRecognizer(target: self, action: #selector(handleTwoFingerCutPan(_:)))
        cutPanGesture.minimumNumberOfTouches = 2
        cutPanGesture.maximumNumberOfTouches = 2
        cutPanGesture.delegate = self
        view.addGestureRecognizer(cutPanGesture)
    }

    private func setupObservers() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleKeyboardFrameChange(_:)),
            name: UIResponder.keyboardWillChangeFrameNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleUndoStateChange),
            name: .NSUndoManagerDidUndoChange,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleUndoStateChange),
            name: .NSUndoManagerDidRedoChange,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleUndoStateChange),
            name: .NSUndoManagerCheckpoint,
            object: nil
        )
    }

    private func bindActionBridge() {
        actionBridge.undo = { [weak self] in
            self?.pkCanvasView.undoManager?.undo()
            self?.refreshUndoFlags()
        }
        actionBridge.redo = { [weak self] in
            self?.pkCanvasView.undoManager?.redo()
            self?.refreshUndoFlags()
        }
        actionBridge.triggerAnimatedCut = { [weak self] in
            self?.animateCutAndCommit()
        }
        actionBridge.currentViewportHeight = { [weak self] in
            self?.view.bounds.height ?? 800
        }
    }

    // MARK: - Store Synchronization

    func syncFromStore() {
        if loadedRevision != store.canvasRevision {
            loadedRevision = store.canvasRevision
            reloadDocumentFromStore()
        } else {
            syncCanvasHeight()
            syncPhotoBlockViews()
            syncTextBlockViews()
        }
        updateToolModeConfiguration()
        refreshUndoFlags()
    }

    private func reloadDocumentFromStore() {
        view.endEditing(true)
        isApplyingExternalDrawing = true
        pkCanvasView.drawing = store.currentDocument.decodedDrawing()
        pkCanvasView.undoManager?.removeAllActions()
        isApplyingExternalDrawing = false

        photoItemViews.values.forEach { $0.removeFromSuperview() }
        photoItemViews.removeAll()

        textItemViews.values.forEach { $0.removeFromSuperview() }
        textItemViews.removeAll()

        syncCanvasHeight()
        syncPhotoBlockViews()
        syncTextBlockViews()
        scrollView.setContentOffset(.zero, animated: false)
    }

    private func syncCanvasHeight() {
        let width = max(view.bounds.width, 320)
        let targetHeight = max(CGFloat(store.currentDocument.metadata.canvasHeight), max(view.bounds.height * 1.5, 1200))
        if abs(documentView.frame.height - targetHeight) > 0.5 || abs(documentView.frame.width - width) > 0.5 {
            documentView.frame = CGRect(x: 0, y: 0, width: width, height: targetHeight)
            scrollView.contentSize = documentView.frame.size
            paperBackgroundView.frame = documentView.bounds
            photoContainerView.frame = documentView.bounds
            pkCanvasView.frame = documentView.bounds
            textContainerView.frame = documentView.bounds
            photoDrawOverlayView.frame = documentView.bounds
        }
    }

    private func syncPhotoBlockViews() {
        let blocks = store.currentDocument.photoBlocks.sorted { $0.zIndex < $1.zIndex }
        let validIDs = Set(blocks.map(\.id))

        for (id, itemView) in photoItemViews where !validIDs.contains(id) {
            itemView.removeFromSuperview()
            photoItemViews.removeValue(forKey: id)
        }

        for block in blocks {
            let url = store.repository.imageURL(filename: block.imageFilename, forNote: store.currentDocument.metadata.id)
            if let existing = photoItemViews[block.id] {
                existing.apply(block: block, imageURL: url)
                existing.isSelectedBlock = (store.selectedBlockID == block.id && store.toolMode == .select)
            } else {
                let itemView = PhotoBlockItemView(block: block, imageURL: url)
                itemView.isSelectedBlock = (store.selectedBlockID == block.id && store.toolMode == .select)
                itemView.onSelect = { [weak self] id in
                    self?.store.selectedBlockID = id
                    self?.syncSelectionStates()
                }
                itemView.onFrameChanged = { [weak self] updated in
                    guard let self else { return }
                    self.store.updatePhotoBlock(updated, viewportHeight: self.view.bounds.height)
                    self.syncCanvasHeight()
                }
                itemView.onToggleFillMode = { [weak self] id in
                    self?.store.togglePhotoFillMode(id: id)
                    self?.syncPhotoBlockViews()
                }
                itemView.onDelete = { [weak self] id in
                    self?.store.deletePhotoBlock(id: id)
                    self?.syncPhotoBlockViews()
                }
                photoContainerView.addSubview(itemView)
                photoItemViews[block.id] = itemView
            }
        }
    }

    private func syncTextBlockViews() {
        let blocks = store.currentDocument.textBlocks.sorted { $0.zIndex < $1.zIndex }
        let validIDs = Set(blocks.map(\.id))

        for (id, itemView) in textItemViews where !validIDs.contains(id) {
            itemView.removeFromSuperview()
            textItemViews.removeValue(forKey: id)
        }

        for block in blocks {
            if let existing = textItemViews[block.id] {
                existing.apply(block: block)
                existing.isSelectedBlock = (store.selectedBlockID == block.id && (store.toolMode == .text || store.toolMode == .select))
            } else {
                let itemView = TextBlockItemView(block: block)
                itemView.isSelectedBlock = (store.selectedBlockID == block.id && (store.toolMode == .text || store.toolMode == .select))
                itemView.onSelect = { [weak self] id in
                    self?.store.selectedBlockID = id
                    self?.syncSelectionStates()
                }
                itemView.onChanged = { [weak self] updated in
                    guard let self else { return }
                    self.store.updateTextBlock(updated, viewportHeight: self.view.bounds.height)
                    self.syncCanvasHeight()
                }
                itemView.onDidEndEditing = { [weak self] id in
                    self?.store.cleanupEmptyTextBlockIfNeeded(id: id)
                    self?.syncTextBlockViews()
                }
                itemView.onDelete = { [weak self] id in
                    self?.store.deleteTextBlock(id: id)
                    self?.syncTextBlockViews()
                }
                textContainerView.addSubview(itemView)
                textItemViews[block.id] = itemView
            }
        }
    }

    private func syncSelectionStates() {
        let allowPhotoSelection = (store.toolMode == .select)
        let allowTextSelection = (store.toolMode == .text || store.toolMode == .select)

        for (id, photoView) in photoItemViews {
            photoView.isSelectedBlock = allowPhotoSelection && (store.selectedBlockID == id)
        }
        for (id, textView) in textItemViews {
            textView.isSelectedBlock = allowTextSelection && (store.selectedBlockID == id)
        }
    }

    private func updateToolModeConfiguration() {
        let mode = store.toolMode
        let isPhone = UIDevice.current.userInterfaceIdiom == .phone

        switch mode {
        case .draw:
            pkCanvasView.isUserInteractionEnabled = true
            let allowFinger = isPhone || store.allowsFingerDrawingOnIPad
            pkCanvasView.drawingPolicy = allowFinger ? .anyInput : .pencilOnly
            scrollView.panGestureRecognizer.minimumNumberOfTouches = allowFinger ? 2 : 1
            photoContainerView.isUserInteractionEnabled = false
            textContainerView.isUserInteractionEnabled = false
            photoDrawOverlayView.isHidden = true
            photoDrawOverlayView.isUserInteractionEnabled = false

            if hasAppeared {
                toolPicker.addObserver(pkCanvasView)
                toolPicker.setVisible(true, forFirstResponder: pkCanvasView)
                if !pkCanvasView.isFirstResponder {
                    pkCanvasView.becomeFirstResponder()
                }
            }

        case .text:
            pkCanvasView.isUserInteractionEnabled = false
            scrollView.panGestureRecognizer.minimumNumberOfTouches = 1
            photoContainerView.isUserInteractionEnabled = false
            textContainerView.isUserInteractionEnabled = true
            photoDrawOverlayView.isHidden = true
            photoDrawOverlayView.isUserInteractionEnabled = false
            hideToolPicker()

        case .photo:
            pkCanvasView.isUserInteractionEnabled = false
            scrollView.panGestureRecognizer.minimumNumberOfTouches = 2
            photoContainerView.isUserInteractionEnabled = false
            textContainerView.isUserInteractionEnabled = false
            photoDrawOverlayView.isHidden = false
            photoDrawOverlayView.isUserInteractionEnabled = true
            view.endEditing(true)
            hideToolPicker()

        case .select:
            pkCanvasView.isUserInteractionEnabled = false
            scrollView.panGestureRecognizer.minimumNumberOfTouches = 1
            photoContainerView.isUserInteractionEnabled = true
            textContainerView.isUserInteractionEnabled = true
            photoDrawOverlayView.isHidden = true
            photoDrawOverlayView.isUserInteractionEnabled = false
            hideToolPicker()
        }

        syncSelectionStates()
    }

    private func hideToolPicker() {
        toolPicker.setVisible(false, forFirstResponder: pkCanvasView)
        if pkCanvasView.isFirstResponder {
            pkCanvasView.resignFirstResponder()
        }
    }

    // MARK: - PKCanvasViewDelegate

    func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
        guard !isApplyingExternalDrawing else { return }
        store.updateDrawing(
            canvasView.drawing,
            canvasWidth: documentView.bounds.width,
            viewportHeight: view.bounds.height
        )
        syncCanvasHeight()
        refreshUndoFlags()
    }

    // MARK: - Gesture Handlers

    @objc private func handleBlankCanvasTap(_ gesture: UITapGestureRecognizer) {
        let point = gesture.location(in: documentView)

        switch store.toolMode {
        case .text:
            if textItemViews.values.contains(where: { $0.frame.insetBy(dx: -8, dy: -8).contains(point) }) {
                return
            }
            if let editing = textItemViews.values.first(where: { $0.isEditingText }) {
                editing.endEditing()
                return
            }
            let newID = store.addTextBlock(
                at: point,
                canvasWidth: documentView.bounds.width,
                viewportHeight: view.bounds.height
            )
            syncCanvasHeight()
            syncTextBlockViews()
            textItemViews[newID]?.beginEditing()

        case .select:
            let hitPhoto = photoItemViews.values.contains { $0.frame.contains(point) }
            let hitText = textItemViews.values.contains { $0.frame.contains(point) }
            if !hitPhoto && !hitText {
                view.endEditing(true)
                store.selectedBlockID = nil
                syncSelectionStates()
            }

        case .draw, .photo:
            break
        }
    }

    @objc private func handleTwoFingerCutPan(_ gesture: UIPanGestureRecognizer) {
        let translation = gesture.translation(in: view)
        let location = gesture.location(in: view)

        switch gesture.state {
        case .began:
            cutStartY = location.y
            impactFeedback.prepare()
        case .changed:
            let progress = cutEvaluator.progress(translation: translation, viewportWidth: view.bounds.width)
            cutSliceOverlayView.updateSlice(
                yPosition: cutStartY,
                progress: progress,
                leftToRight: translation.x >= 0
            )
        case .ended:
            if cutEvaluator.shouldCommitCut(translation: translation, viewportWidth: view.bounds.width) {
                cutSliceOverlayView.reset()
                impactFeedback.impactOccurred()
                _ = store.performCut()
                syncFromStore()
            } else {
                cutSliceOverlayView.reset()
            }
        case .cancelled, .failed:
            cutSliceOverlayView.reset()
        default:
            break
        }
    }

    func animateCutAndCommit() {
        view.endEditing(true)
        if !store.isViewingActiveNote || store.currentDocument.isEmpty {
            _ = store.performCut()
            syncFromStore()
            return
        }
        impactFeedback.prepare()
        cutSliceOverlayView.playAnimatedCut { [weak self] in
            guard let self else { return }
            self.impactFeedback.impactOccurred()
            _ = self.store.performCut()
            self.syncFromStore()
        }
    }

    // MARK: - UIGestureRecognizerDelegate

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        if gestureRecognizer === cutPanGesture {
            let velocity = cutPanGesture.velocity(in: view)
            return abs(velocity.x) > abs(velocity.y) * 1.4 && abs(velocity.x) > 80
        }
        return true
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        if gestureRecognizer === blankTapGesture {
            return true
        }
        return false
    }

    // MARK: - Keyboard & Undo Notifications

    @objc private func handleKeyboardFrameChange(_ notification: Notification) {
        guard let userInfo = notification.userInfo,
              let endFrame = userInfo[UIResponder.keyboardFrameEndUserInfoKey] as? CGRect else {
            return
        }
        let converted = view.convert(endFrame, from: nil)
        let overlap = max(0, view.bounds.maxY - converted.minY)
        let bottomInset = overlap > 0 ? overlap + 24 : 0
        scrollView.contentInset.bottom = bottomInset
        scrollView.verticalScrollIndicatorInsets.bottom = bottomInset

        if overlap > 0, let activeText = textItemViews.values.first(where: { $0.isEditingText }) {
            let visibleRect = activeText.frame.insetBy(dx: 0, dy: -24)
            scrollView.scrollRectToVisible(visibleRect, animated: true)
        }
    }

    @objc private func handleUndoStateChange() {
        refreshUndoFlags()
    }

    private func refreshUndoFlags() {
        store.canUndo = pkCanvasView.undoManager?.canUndo ?? false
        store.canRedo = pkCanvasView.undoManager?.canRedo ?? false
    }
}
