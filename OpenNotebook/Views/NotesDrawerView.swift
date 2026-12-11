import SwiftUI

struct NotesDrawerView: View {
    @Bindable var store: NotebookStore
    let onDismiss: () -> Void

    @State private var noteToRename: NoteMetadata?
    @State private var renameDraft: String = ""
    @State private var noteToDelete: NoteMetadata?

    var body: some View {
        NavigationStack {
            List {
                // Active Endless Note section
                if let active = store.activeNoteMetadata {
                    Section("Current Endless Note") {
                        noteRow(for: active, isCurrentActive: true)
                    }
                }

                // Archived (Cut) Notes section
                Section {
                    if store.savedNotes.isEmpty {
                        ContentUnavailableView(
                            "No Saved Notes Yet",
                            systemImage: "scissors",
                            description: Text("Tap the scissors button or swipe horizontally with two fingers to cut and save your current note.")
                        )
                        .listRowBackground(Color.clear)
                    } else {
                        ForEach(store.savedNotes) { note in
                            noteRow(for: note, isCurrentActive: false)
                                .swipeActions(edge: .trailing, allowsFullSwipe: false) {
                                    Button(role: .destructive) {
                                        noteToDelete = note
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                    Button {
                                        startRename(note)
                                    } label: {
                                        Label("Rename", systemImage: "pencil")
                                    }
                                    .tint(.indigo)
                                }
                                .contextMenu {
                                    Button {
                                        startRename(note)
                                    } label: {
                                        Label("Rename", systemImage: "pencil")
                                    }
                                    Button(role: .destructive) {
                                        noteToDelete = note
                                    } label: {
                                        Label("Delete", systemImage: "trash")
                                    }
                                }
                        }
                    }
                } header: {
                    HStack {
                        Text("Saved Notes")
                        Spacer()
                        if !store.savedNotes.isEmpty {
                            Text("\(store.savedNotes.count)")
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("FlexibleNotebook")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done", action: onDismiss)
                        .fontWeight(.semibold)
                }
            }
            .alert("Rename Note", isPresented: Binding(
                get: { noteToRename != nil },
                set: { if !$0 { noteToRename = nil } }
            )) {
                TextField("Note title", text: $renameDraft)
                Button("Save") {
                    if let target = noteToRename {
                        store.renameNote(id: target.id, newTitle: renameDraft)
                    }
                    noteToRename = nil
                }
                Button("Cancel", role: .cancel) {
                    noteToRename = nil
                }
            } message: {
                Text("Leave blank to use the automatic title.")
            }
            .confirmationDialog(
                "Delete this saved note?",
                isPresented: Binding(
                    get: { noteToDelete != nil },
                    set: { if !$0 { noteToDelete = nil } }
                ),
                titleVisibility: .visible
            ) {
                Button("Delete Note", role: .destructive) {
                    if let target = noteToDelete {
                        store.deleteNote(id: target.id)
                    }
                    noteToDelete = nil
                }
                Button("Cancel", role: .cancel) {
                    noteToDelete = nil
                }
            } message: {
                Text("This permanently deletes the note and its photos.")
            }
        }
    }

    @ViewBuilder
    private func noteRow(for metadata: NoteMetadata, isCurrentActive: Bool) -> some View {
        let isSelected = (store.selectedNoteID == metadata.id)
        Button {
            store.selectNote(id: metadata.id)
            onDismiss()
        } label: {
            HStack(spacing: 12) {
                NoteThumbnailView(
                    url: store.repository.thumbnailURL(forNote: metadata.id),
                    version: store.thumbnailVersion
                )
                .frame(width: 72, height: 52)
                .clipShape(RoundedRectangle(cornerRadius: 7))
                .overlay(
                    RoundedRectangle(cornerRadius: 7)
                        .stroke(isSelected ? Color.accentColor : Color.black.opacity(0.1), lineWidth: isSelected ? 2 : 1)
                )

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 6) {
                        Text(NoteTitleGenerator.displayTitle(for: metadata))
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)

                        if isCurrentActive {
                            Text("LIVE")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 2)
                                .background(Color.accentColor, in: Capsule())
                        }
                    }

                    Text(NoteTitleGenerator.subtitleDate(for: metadata))
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    HStack(spacing: 8) {
                        if metadata.hasInk {
                            Label("Ink", systemImage: "scribble")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        if metadata.textPreview != nil {
                            Label("Text", systemImage: "text.alignleft")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                        if metadata.photoCount > 0 {
                            Label("\(metadata.photoCount)", systemImage: "photo")
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(Color.accentColor)
                }
            }
            .padding(.vertical, 4)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func startRename(_ note: NoteMetadata) {
        renameDraft = note.title ?? ""
        noteToRename = note
    }
}

private struct NoteThumbnailView: View {
    let url: URL
    let version: Int

    var body: some View {
        let _ = version
        if let uiImage = UIImage(contentsOfFile: url.path) {
            Image(uiImage: uiImage)
                .resizable()
                .scaledToFill()
        } else {
            ZStack {
                Color(red: 0.992, green: 0.988, blue: 0.976)
                Image(systemName: "note.text")
                    .font(.caption)
                    .foregroundStyle(.secondary.opacity(0.5))
            }
        }
    }
}
