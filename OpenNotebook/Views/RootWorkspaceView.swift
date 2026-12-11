import PhotosUI
import SwiftUI
import UIKit

struct RootWorkspaceView: View {
    @State var store: NotebookStore
    @State private var actionBridge = CanvasActionBridge()

    @State private var isShowingNotesDrawer = false
    @State private var isShowingPhotoSourceChooser = false
    @State private var isShowingPhotoLibrary = false
    @State private var isShowingCamera = false
    @State private var isShowingCameraDeniedAlert = false
    @State private var selectedPhotoItem: PhotosPickerItem?

    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack(spacing: 0) {
            WorkspaceToolbarView(
                store: store,
                onOpenDrawer: {
                    store.flushSave()
                    isShowingNotesDrawer = true
                },
                onUndo: {
                    actionBridge.undo?()
                },
                onRedo: {
                    actionBridge.redo?()
                },
                onCut: {
                    actionBridge.triggerAnimatedCut?()
                }
            )

            ZStack(alignment: .top) {
                EndlessCanvasView(store: store, actionBridge: actionBridge)
                    .ignoresSafeArea(edges: .bottom)

                // Contextual top banners
                VStack(spacing: 8) {
                    if !store.isViewingActiveNote {
                        savedNoteBanner
                    }

                    if store.toolMode == .photo {
                        modeHintBanner(
                            icon: "rectangle.dashed",
                            text: "Drag anywhere on the canvas to draw a photo area"
                        )
                    } else if store.toolMode == .text {
                        modeHintBanner(
                            icon: "textbox",
                            text: "Tap anywhere on the page to start typing"
                        )
                    }
                }
                .padding(.top, 10)
                .padding(.horizontal, 14)

                // Bottom toast + Undo Cut
                if let toast = store.toastMessage {
                    VStack {
                        Spacer()
                        HStack(spacing: 12) {
                            Text(toast)
                                .font(.subheadline.weight(.medium))
                                .foregroundStyle(.white)

                            if store.lastCutSnapshot != nil {
                                Button("Undo") {
                                    store.undoLastCut()
                                }
                                .font(.subheadline.weight(.bold))
                                .foregroundStyle(Color(red: 1.0, green: 0.78, blue: 0.45))
                            }
                        }
                        .padding(.horizontal, 16)
                        .padding(.vertical, 11)
                        .background(Color.black.opacity(0.84), in: Capsule())
                        .shadow(color: .black.opacity(0.2), radius: 8, y: 4)
                        .padding(.bottom, 28)
                    }
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .animation(.spring(duration: 0.28), value: store.toastMessage)
                }
            }
        }
        .sheet(isPresented: $isShowingNotesDrawer) {
            NotesDrawerView(store: store) {
                isShowingNotesDrawer = false
            }
            .presentationDetents([.large])
        }
        .confirmationDialog(
            "Place Photo",
            isPresented: $isShowingPhotoSourceChooser,
            titleVisibility: .visible
        ) {
            Button("Choose from Photo Library") {
                isShowingPhotoLibrary = true
            }

            if CameraPermissionHelper.isCameraAvailable {
                Button("Take Photo") {
                    Task {
                        let granted = await CameraPermissionHelper.requestAccessIfNeeded()
                        if granted {
                            isShowingCamera = true
                        } else {
                            store.cancelPhotoPlacement()
                            isShowingCameraDeniedAlert = true
                        }
                    }
                }
            }

            Button("Cancel", role: .cancel) {
                store.cancelPhotoPlacement()
            }
        } message: {
            Text("Insert a photo into the area you drew.")
        }
        .photosPicker(
            isPresented: $isShowingPhotoLibrary,
            selection: $selectedPhotoItem,
            matching: .images,
            photoLibrary: .shared()
        )
        .fullScreenCover(isPresented: $isShowingCamera) {
            CameraPickerView(
                onCapture: { image in
                    isShowingCamera = false
                    let viewportHeight = actionBridge.currentViewportHeight?() ?? 800
                    store.commitPhotoPlacement(image: image, viewportHeight: viewportHeight)
                },
                onCancel: {
                    isShowingCamera = false
                    store.cancelPhotoPlacement()
                }
            )
            .ignoresSafeArea()
        }
        .alert("Camera Access Needed", isPresented: $isShowingCameraDeniedAlert) {
            Button("Open Settings") {
                if let url = URL(string: UIApplication.openSettingsURLString) {
                    UIApplication.shared.open(url)
                }
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Enable Camera access in Settings to take photos directly onto your notes.")
        }
        .onChange(of: store.pendingPhotoRect) { _, newRect in
            if newRect != nil {
                isShowingPhotoSourceChooser = true
            }
        }
        .onChange(of: selectedPhotoItem) { _, newItem in
            guard let newItem else { return }
            Task {
                if let data = try? await newItem.loadTransferable(type: Data.self),
                   let image = UIImage(data: data) {
                    let viewportHeight = actionBridge.currentViewportHeight?() ?? 800
                    store.commitPhotoPlacement(image: image, viewportHeight: viewportHeight)
                } else {
                    store.cancelPhotoPlacement()
                }
                selectedPhotoItem = nil
            }
        }
        .onChange(of: isShowingPhotoLibrary) { _, presented in
            if !presented && selectedPhotoItem == nil && store.pendingPhotoRect != nil {
                // Defer slightly so selectedPhotoItem update arrives first when user picks an image
                Task {
                    try? await Task.sleep(for: .milliseconds(350))
                    if selectedPhotoItem == nil && !isShowingCamera && !isShowingPhotoSourceChooser {
                        store.cancelPhotoPlacement()
                    }
                }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            if phase == .inactive || phase == .background {
                store.flushSave()
            }
        }
    }

    private var savedNoteBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "archivebox.fill")
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(NoteTitleGenerator.displayTitle(for: store.currentDocument.metadata))
                .font(.caption.weight(.semibold))
                .lineLimit(1)
            Spacer(minLength: 4)
            Button("Return to Live Note") {
                store.returnToActiveNote()
            }
            .font(.caption.weight(.bold))
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(.ultraThinMaterial, in: Capsule())
        .shadow(color: .black.opacity(0.08), radius: 4, y: 2)
    }

    private func modeHintBanner(icon: String, text: String) -> some View {
        HStack(spacing: 6) {
            Image(systemName: icon)
                .font(.caption.weight(.semibold))
            Text(text)
                .font(.caption.weight(.medium))
        }
        .foregroundStyle(.primary)
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(.ultraThinMaterial, in: Capsule())
        .shadow(color: .black.opacity(0.06), radius: 3, y: 1)
    }
}
