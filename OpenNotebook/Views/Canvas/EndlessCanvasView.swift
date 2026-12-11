import SwiftUI

struct EndlessCanvasView: UIViewControllerRepresentable {
    let store: NotebookStore
    let actionBridge: CanvasActionBridge

    func makeUIViewController(context: Context) -> EndlessCanvasController {
        EndlessCanvasController(store: store, actionBridge: actionBridge)
    }

    func updateUIViewController(_ uiViewController: EndlessCanvasController, context: Context) {
        // Read observable dependencies so SwiftUI tracks updates cleanly
        _ = store.canvasRevision
        _ = store.toolMode
        _ = store.allowsFingerDrawingOnIPad
        _ = store.selectedBlockID
        _ = store.currentDocument.metadata.canvasHeight
        _ = store.currentDocument.photoBlocks
        _ = store.currentDocument.textBlocks
        uiViewController.syncFromStore()
    }
}
