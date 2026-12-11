import SwiftUI

struct WorkspaceToolbarView: View {
    @Bindable var store: NotebookStore
    let onOpenDrawer: () -> Void
    let onUndo: () -> Void
    let onRedo: () -> Void
    let onCut: () -> Void

    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    private var isCompact: Bool {
        horizontalSizeClass == .compact
    }

    private var isIPad: Bool {
        UIDevice.current.userInterfaceIdiom == .pad
    }

    var body: some View {
        HStack(spacing: isCompact ? 6 : 12) {
            // Left: Notes Drawer button
            Button(action: onOpenDrawer) {
                HStack(spacing: 5) {
                    Image(systemName: "sidebar.left")
                        .font(.system(size: 16, weight: .semibold))
                    if !isCompact {
                        Text("Notes")
                            .font(.subheadline.weight(.semibold))
                    }
                }
                .padding(.horizontal, isCompact ? 9 : 12)
                .padding(.vertical, 7)
                .background(.ultraThinMaterial, in: Capsule())
            }
            .tint(.primary)
            .accessibilityLabel("Open Notes Drawer")

            Spacer(minLength: 4)

            // Center: Tool mode switcher
            HStack(spacing: 2) {
                ForEach(CanvasToolMode.allCases) { mode in
                    let isSelected = store.toolMode == mode
                    Button {
                        withAnimation(.snappy(duration: 0.18)) {
                            store.toolMode = mode
                        }
                    } label: {
                        HStack(spacing: 4) {
                            Image(systemName: mode.systemImage)
                                .font(.system(size: 14, weight: .semibold))
                            if !isCompact {
                                Text(mode.label)
                                    .font(.caption.weight(.semibold))
                            }
                        }
                        .padding(.horizontal, isCompact ? 10 : 12)
                        .padding(.vertical, 7)
                        .foregroundStyle(isSelected ? .white : .primary)
                        .background(
                            isSelected ? Color.accentColor : Color.clear,
                            in: Capsule()
                        )
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(mode.label)
                    .accessibilityHint(mode.accessibilityHint)
                }
            }
            .padding(3)
            .background(.ultraThinMaterial, in: Capsule())

            Spacer(minLength: 4)

            // Right: Optional iPad finger-draw toggle, Undo/Redo, Cut
            HStack(spacing: isCompact ? 4 : 8) {
                if isIPad && store.toolMode == .draw {
                    Button {
                        store.allowsFingerDrawingOnIPad.toggle()
                    } label: {
                        Image(systemName: store.allowsFingerDrawingOnIPad ? "hand.draw.fill" : "pencil.and.outline")
                            .font(.system(size: 15, weight: .semibold))
                            .padding(8)
                            .background(.ultraThinMaterial, in: Circle())
                    }
                    .tint(store.allowsFingerDrawingOnIPad ? .accentColor : .secondary)
                    .accessibilityLabel(store.allowsFingerDrawingOnIPad ? "Finger drawing enabled" : "Apple Pencil only drawing")
                }

                HStack(spacing: 2) {
                    Button(action: onUndo) {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.system(size: 14, weight: .semibold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 7)
                    }
                    .disabled(!store.canUndo)
                    .accessibilityLabel("Undo")

                    Button(action: onRedo) {
                        Image(systemName: "arrow.uturn.forward")
                            .font(.system(size: 14, weight: .semibold))
                            .padding(.horizontal, 7)
                            .padding(.vertical, 7)
                    }
                    .disabled(!store.canRedo)
                    .accessibilityLabel("Redo")
                }
                .background(.ultraThinMaterial, in: Capsule())
                .tint(.primary)

                Button(action: onCut) {
                    HStack(spacing: 4) {
                        Image(systemName: "scissors")
                            .font(.system(size: 14, weight: .bold))
                        if !isCompact {
                            Text("Cut")
                                .font(.subheadline.weight(.semibold))
                        }
                    }
                    .foregroundStyle(.white)
                    .padding(.horizontal, isCompact ? 10 : 13)
                    .padding(.vertical, 7)
                    .background(Color(red: 0.90, green: 0.32, blue: 0.22), in: Capsule())
                }
                .accessibilityLabel("Cut Note")
                .accessibilityHint("Saves the current note and starts a fresh endless note")
            }
        }
        .padding(.horizontal, isCompact ? 10 : 18)
        .padding(.vertical, 8)
        .background(
            Color(red: 0.975, green: 0.970, blue: 0.955)
                .shadow(color: .black.opacity(0.06), radius: 4, y: 2)
                .ignoresSafeArea(edges: .top)
        )
    }
}
