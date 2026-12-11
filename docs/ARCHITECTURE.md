# OpenNotebook — Technical Architecture

**Last Updated:** 2026-12-11  
**Target Platform:** iOS 17.0+ / iPadOS 17.0+ (Universal)  
**Toolchain:** Swift 5.9+, SwiftUI, PencilKit, PhotosUI, XcodeGen

---

## 1. Architectural Overview

OpenNotebook uses a clean, dependency-free native Swift architecture with strict separation between **domain models**, **persistence**, **canvas interaction engine**, and **SwiftUI presentation**.

```
┌──────────────────────────────────────────────────────────┐
│                     SwiftUI App Shell                    │
│  AppRootView · NotesDrawerView · WorkspaceToolbarView    │
└───────────────────────────┬──────────────────────────────┘
                            │ @Observable ViewModels
┌───────────────────────────▼──────────────────────────────┐
│                 Application / State Layer                │
│     NotebookStore · NoteEditorViewModel · CanvasMode     │
└──────────────┬───────────────────────────┬───────────────┘
               │                           │
┌──────────────▼──────────────┐  ┌─────────▼───────────────┐
│   Endless Canvas Engine     │  │   Persistence Layer     │
│  UIViewRepresentable host:  │  │  FileNoteRepository     │
│  · UIScrollView             │  │  (Package-per-Note on   │
│  · Photo & Text overlays    │  │   Application Support)  │
│  · PKCanvasView (ink)       │  │  · Atomic JSON + Data   │
│  · Photo-Rect draw overlay  │  │  · Image & Thumbnail    │
│  · Cut-Slice gesture layer  │  │    codec / downsampler  │
└─────────────────────────────┘  └─────────────────────────┘
```

### Why Zero Third-Party Runtime Dependencies?
Using 100% first-party Apple frameworks (`SwiftUI`, `UIKit`, `PencilKit`, `PhotosUI`, `UniformTypeIdentifiers`) eliminates package resolution flakes in CI, minimizes binary size, guarantees immediate compatibility with future iOS SDKs, and delivers best-in-class Apple Pencil latency.

---

## 2. Endless Canvas Architecture

The core engineering challenge of OpenNotebook is harmonizing **infinite vertical scrolling**, **low-latency PencilKit ink**, **interactive typed text blocks**, **draw-to-place photo rectangles**, and **cut slice gestures** in one unified coordinate space.

### 2.1 Unified Coordinate Space & View Hierarchy

Rather than fighting nested `ScrollView` + `PKCanvasView` gesture conflicts, we host the canvas inside a single `UIViewControllerRepresentable` / `UIViewRepresentable` (`EndlessCanvasHostView`) built around a synchronized container:

```
EndlessCanvasScrollView (UIScrollView — vertical scrolling, contentSize.height grows dynamically)
 └── CanvasDocumentView (UIView — width == scrollView.bounds.width, height == canvasHeight)
      ├── 1. PaperBackgroundView         (subtle paper surface / margin guides)
      ├── 2. PhotoBlocksContainerView    (UIImageView frames + selection/resize handles)
      ├── 3. PKCanvasView                (transparent background, scrollEnabled = false,
      │                                   frame == CanvasDocumentView.bounds; ink renders
      │                                   ABOVE photos so users can annotate photos!)
      ├── 4. TextBlocksContainerView     (UITextView blocks + drag/resize/delete chrome)
      ├── 5. PhotoDrawOverlayView        (active only in .photo mode: captures drag to draw
      │                                   dashed rectangle in canvas coordinates)
      └── 6. CutSliceOverlayView         (visual animated dashed cut line + scissors indicator
                                          triggered by toolbar or two-finger horizontal swipe)
```

#### Why `PKCanvasView.isScrollEnabled = false` inside an outer `UIScrollView`?
- Every element—ink strokes, photo rectangles, and typed text blocks—shares the **exact same `(x, y)` canvas coordinate system** (`CanvasDocumentView.bounds`).
- Resizing `CanvasDocumentView` downward automatically expands `PKCanvasView`, photo space, and text space simultaneously with zero offset drift.
- When switching modes (`Draw`, `Text`, `Photo`, `Select`), hit-testing and touch routing are deterministic and crisp:
  - **Draw mode:** `PKCanvasView` receives Pencil touches (and finger touches when finger-drawing is enabled). Two-finger pan scrolls the outer `UIScrollView`. On iPad with finger-drawing off, single-finger pan scrolls naturally while Apple Pencil writes seamlessly!
  - **Text mode:** `PKCanvasView.isUserInteractionEnabled = false`; tapping blank space creates & focuses a text block at `(x, y)`; dragging a text block header repositions it.
  - **Photo mode:** `PhotoDrawOverlayView` intercepts single-finger/Pencil drags to draw the target rectangle; lifting the touch emits `CGRect` in canvas coordinates and triggers the Camera / Photo Library picker.
  - **Select / Pan mode:** `PKCanvasView.isUserInteractionEnabled = false`; single-finger drags scroll the canvas smoothly, while tapping any photo or text block selects it for moving, resizing, editing, or deleting.

### 2.2 Dynamic Vertical Expansion Algorithm (`CanvasGrowthEngine`)

A pure, unit-tested helper computes the required canvas height:

- `minimumHeight = max(viewportHeight * 1.5, 1200)`
- `bottomBuffer = 450` pt
- `growthIncrement = 800` pt
- `contentBottomY = max(drawingBounds.maxY, max(textBlocks.map(\.frame.maxY)), max(photoBlocks.map(\.frame.maxY)))`
- Whenever `contentBottomY + bottomBuffer > currentCanvasHeight`:
  - `newHeight = ceil((contentBottomY + bottomBuffer) / growthIncrement) * growthIncrement`
  - Expand `CanvasDocumentView` height and `UIScrollView.contentSize.height` without altering `contentOffset`.

This guarantees the user always has generous runway below their lowest stroke, text block, or photo while keeping memory bounded for short notes.

### 2.3 Horizontal Cut-Slice Gesture

To prevent accidental cuts during normal handwriting (e.g., underlining or crossing out words):
- The **Scissors toolbar button** is always one tap away.
- The **Slice gesture** uses a **two-finger horizontal pan** across ≥ 55% of the viewport width with limited vertical drift (`|dy| < 60 pt`), rendering a real-time dashed tear/cut line across the canvas as you swipe. Releasing past the threshold commits the Cut with haptic feedback; releasing early cancels cleanly.

---

## 3. Data Model & On-Disk Persistence

### 3.1 Domain Models

```swift
struct NoteMetadata: Codable, Identifiable, Equatable {
    let id: UUID
    var title: String?          // User override; nil uses auto-derived title
    var createdAt: Date
    var updatedAt: Date
    var cutAt: Date?            // nil == currently active endless note
    var canvasHeight: Double
    var canvasWidth: Double     // Reference width at last layout
    var hasInk: Bool
    var textPreview: String?    // First line of typed text for list display
    var photoCount: Int
}

struct TextBlock: Codable, Identifiable, Equatable {
    let id: UUID
    var text: String
    var frame: CodableRect      // In canvas coordinates
    var fontStyle: TextFontStyle // .small, .body, .heading
    var zIndex: Int
}

struct PhotoBlock: Codable, Identifiable, Equatable {
    let id: UUID
    var imageFilename: String   // Stored under images/<uuid>.jpg
    var frame: CodableRect      // Exact drawn rectangle in canvas coordinates
    var contentMode: PhotoFillMode // .fill, .fit
    var zIndex: Int
}
```

### 3.2 Package-Per-Note Directory Layout

Stored under `FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)/OpenNotebook/Notes/`:

```
OpenNotebook/
└── Notes/
    ├── index.json                       # Lightweight cached list of NoteMetadata for instant drawer load
    └── <note-uuid>/
        ├── metadata.json                # Authoritative NoteMetadata
        ├── blocks.json                  # [TextBlock] + [PhotoBlock]
        ├── drawing.pkdrawing            # Raw PKDrawing.dataRepresentation()
        ├── thumbnail.png                # Downscaled preview (400px wide) for Notes Drawer
        └── images/
            ├── <photo-uuid-1>.jpg       # Compressed JPEG (max 2400px long edge, quality 0.85)
            └── <photo-uuid-2>.jpg
```

#### Why Package-Per-Note File Storage?
- **Zero migration headaches** compared to CoreData/SwiftData binary blobs.
- **Fast startup:** Only `index.json` + the active note are loaded on launch; past notes load lazily on tap.
- **Future-proof for iCloud Drive / CloudKit:** Each note is an isolated self-contained bundle with immutable image files.
- **Testable:** `FileNoteRepository` accepts any base `URL`, making unit tests against temporary directories fast and completely deterministic.

---

## 4. Module & Repository Layout

```
opennotebook/
├── project.yml                          # XcodeGen project specification
├── ExportOptions.plist.template         # Cloud Signing export config template for CI
├── README.md
├── docs/
│   ├── REQUIREMENTS.md
│   ├── ARCHITECTURE.md
│   └── TESTFLIGHT_SETUP.md
├── .github/
│   └── workflows/
│       ├── ci.yml                       # PR & main: generate project, build, run XCTests
│       └── testflight.yml               # Release: unsigned archive + Cloud Sign + TestFlight upload
├── OpenNotebook/
│   ├── App/
│   │   ├── OpenNotebookApp.swift
│   │   └── AppDependencies.swift
│   ├── Models/
│   │   ├── NoteMetadata.swift
│   │   ├── CanvasBlocks.swift
│   │   ├── NoteDocument.swift
│   │   └── CanvasToolMode.swift
│   ├── Persistence/
│   │   ├── NoteRepository.swift
│   │   ├── FileNoteRepository.swift
│   │   ├── ImageProcessor.swift
│   │   └── ThumbnailRenderer.swift
│   ├── Engine/
│   │   ├── CanvasGrowthEngine.swift
│   │   ├── CutGestureEvaluator.swift
│   │   └── NoteTitleGenerator.swift
│   ├── ViewModels/
│   │   ├── NotebookStore.swift
│   │   └── NoteEditorViewModel.swift
│   ├── Views/
│   │   ├── RootWorkspaceView.swift
│   │   ├── WorkspaceToolbarView.swift
│   │   ├── NotesDrawerView.swift
│   │   ├── Canvas/
│   │   │   ├── EndlessCanvasView.swift
│   │   │   ├── EndlessCanvasController.swift
│   │   │   ├── TextBlockView.swift
│   │   │   ├── PhotoBlockView.swift
│   │   │   ├── PhotoDrawOverlayView.swift
│   │   │   └── CutSliceOverlayView.swift
│   │   └── Media/
│   │       └── CameraPickerView.swift
│   └── Resources/
│       ├── Info.plist
│       └── Assets.xcassets/
│           └── AppIcon.appiconset/
└── OpenNotebookTests/
    ├── CanvasGrowthEngineTests.swift
    ├── CutGestureEvaluatorTests.swift
    ├── NoteTitleGeneratorTests.swift
    ├── FileNoteRepositoryTests.swift
    └── NotebookStoreTests.swift
```

---

## 5. Testing & Quality Strategy

Because development takes place in a Linux workspace and compilation runs on GitHub Actions macOS runners:
1. **XcodeGen (`project.yml`)** is the single source of truth for the `.xcodeproj`, eliminating broken hand-edited `.pbxproj` files.
2. **Every Pull Request** automatically triggers `.github/workflows/ci.yml` on `macos-latest` (Apple Silicon), which:
   - Generates `OpenNotebook.xcodeproj` via `xcodegen generate`
   - Compiles the app for iOS Simulator (`xcodebuild build-for-testing`)
   - Executes all `XCTest` unit tests on an iPhone/iPad Simulator (`xcodebuild test`)
3. **Pure Logic Isolation:** Canvas growth math, cut-gesture evaluation, title generation, repository CRUD/atomic writes, and store state transitions (including active-note cut & undo-cut) are designed as pure, testable Swift types with comprehensive `XCTest` coverage.
4. **Release Verification:** Before any TestFlight upload, the release workflow runs tests first and only archives/uploads if tests pass.
