# OpenNotebook — Product Requirements Document (PRD)

**Status:** Draft v1.0 (Pending Product Owner Sign-Off)  
**Last Updated:** 2026-12-11  
**Target Release:** v1.0 (TestFlight)  
**Repository:** `pmaxai/opennotebook`

---

## 1. Product Vision & Goals

OpenNotebook is an **endless digital notepad** for iPhone and iPad designed around the tactile simplicity of an infinite roll of paper. Instead of forcing users to create titled files before capturing a thought, the app opens directly onto an active, continuously expanding notepad.

When a topic or session is finished, the user makes a **"cut"**: the current note is cleanly detached and archived for future access, and a fresh endless canvas begins immediately.

### Guiding Principles for v1
1. **Immediate Capture:** Launching the app puts the user straight on the active note with zero onboarding friction.
2. **Simple, Polished Core:** Nail handwriting, typed text, draw-to-place photos, and the cut workflow before adding secondary features.
3. **Built to Evolve:** Keep the data format, modular architecture, and CI/CD pipeline clean so post-v1 features (iCloud sync, OCR/search, PDF export, templates) can be added cleanly without rewrites.

---

## 2. Roles & Governance

| Role | Responsibilities |
| --- | --- |
| **Product Owner** | Sets product direction, approves requirements, provides App Store Connect identifiers & repository secrets, tests TestFlight builds, approves releases. |
| **Engineering (AI Agent)** | Owns architecture, code, tests, CI/CD workflows, documentation updates, and all Git branches / Pull Requests. |

---

## 3. Target Platforms & Compatibility

| Attribute | Requirement |
| --- | --- |
| **Devices** | Universal — iPhone and iPad |
| **Minimum OS** | iOS 17.0 / iPadOS 17.0 |
| **Orientations** | Portrait & Landscape (all orientations on iPad; Portrait & Landscape on iPhone) |
| **Input Methods** | Apple Pencil (1st/2nd gen, USB-C, Pro), Finger touch, Hardware & Software Keyboards |
| **Distribution** | TestFlight via automated GitHub Actions pipeline |

---

## 4. v1 Functional Requirements

### 4.1 Endless Vertical Notepad Canvas (`REQ-01`)

**User Story:**  
As a user, I want an endless vertically scrolling canvas so that I never run out of space while taking notes.

**Requirements:**
- The canvas has a fixed logical width matched to the viewport width (adapting gracefully across iPhone/iPad and orientation changes) and expands vertically downward without a fixed page limit.
- Initial canvas height starts at least `1.5×` the screen height so scrolling feels spacious immediately.
- Whenever the user writes ink, places a text block, or places a photo within the bottom buffer zone (e.g., within `400 pt` of the current bottom edge), the canvas automatically extends downward by an additional increment (e.g., `+800 pt`) smoothly without interrupting the active stroke or scroll position.
- Supports standard two-finger / non-drawing vertical scrolling and subtle paper-like styling (clean light paper surface in v1, with high-contrast ink legibility).
- Supports Undo and Redo actions in the top toolbar.

**Acceptance Criteria:**
- [ ] User can continuously write, type, and add photos down past multiple screen heights without hitting a hard bottom wall.
- [ ] Extending the canvas does not jump the scroll position or cancel an active PencilKit stroke.
- [ ] Undo and Redo revert/reapply ink strokes and block operations cleanly.

---

### 4.2 Handwriting Input (`REQ-02`)

**User Story:**  
As a user, I want to write or sketch naturally anywhere on the endless canvas using Apple Pencil or my finger.

**Requirements:**
- Powered by native **PencilKit** (`PKCanvasView`) for low-latency ink rendering and ProMotion support.
- Handwriting remains preserved as rich vector ink strokes (not forcibly converted to typed text).
- Exposes native `PKToolPicker` (pen, marker, pencil, eraser, lasso, color picker, stroke width) when in **Draw** mode.
- **iPad Pencil-first ergonomics:** On iPad, when Apple Pencil is used, drawing works seamlessly while finger gestures can scroll the canvas; a toggle allows enabling/disabling finger drawing at any time.
- **iPhone ergonomics:** Finger drawing is enabled by default in **Draw** mode; users can switch to a **Scroll / Select** mode (or use two-finger scroll) to navigate smoothly without accidental marks.

**Acceptance Criteria:**
- [ ] Writing with Apple Pencil on iPad or finger on iPhone produces smooth, responsive ink strokes.
- [ ] Switching tools/colors/eraser in the tool picker works reliably.
- [ ] Scrolling does not leave stray ink marks when in Select/Scroll mode or when finger-drawing is disabled on iPad.

---

### 4.3 Keyboard Text Input (`REQ-03`)

**User Story:**  
As a user, I want to type notes with the keyboard alongside my handwriting anywhere on the canvas.

**Requirements:**
- Users can select the **Text** tool from the toolbar and tap anywhere on the canvas to create a new typed text block at that position.
- Tapping an existing text block activates inline keyboard editing.
- Text blocks automatically grow vertically as more lines are typed (and trigger endless canvas expansion if nearing the bottom).
- Each text block supports:
  - Dragging to reposition anywhere on the canvas
  - Resizing horizontal width via a drag handle
  - Deleting the block via a compact contextual action bar / menu
  - Basic font size adjustment (Small / Body / Heading) in v1
- Removing all text and dismissing an empty newly created text block cleans it up automatically so invisible empty boxes do not clutter the canvas.
- Keyboard avoidance scrolls the active text block cleanly into view above the on-screen keyboard.

**Acceptance Criteria:**
- [ ] Tapping on the canvas in Text mode opens the keyboard and lets the user type immediately.
- [ ] Text blocks can be moved, resized horizontally, edited again later, and deleted.
- [ ] Typed text and handwritten ink coexist on the same canvas and persist across app restarts.

---

### 4.4 Draw-to-Place Photo Insertion (`REQ-04`)

**User Story:**  
As a user, I want to draw an area on my note where a photo should go, and then insert a photo from my library or take a new one with the camera.

**Requirements:**
- Users activate the **Photo** tool from the toolbar.
- While the Photo tool is active, dragging across the canvas draws a live dashed bounding rectangle showing the target photo frame in canvas coordinates.
- Minimum drawn size guard (e.g., if the user taps or draws a rectangle smaller than `44 × 44 pt`, either default to a sensible frame size like `240 × 180 pt` centered on the tap or cancel with a subtle hint — default frame on accidental tiny drag avoids frustration).
- Upon lifting the finger/Pencil, an action sheet / popover immediately offers:
  1. **Choose from Photo Library** (`PhotosPicker` — no full library permission required on iOS 17+)
  2. **Take Photo** (`UIImagePickerController` with `.camera` source, shown when the device has a camera)
  3. **Cancel** (discards the pending rectangle)
- Once an image is selected or captured:
  - The photo is placed inside the exact drawn rectangle on the canvas.
  - Default framing fits/fills cleanly within the drawn rectangle (with option to toggle Fit/Fill or adjust frame size via corner resize handles).
  - The user can subsequently select the photo block to move, resize, or delete it.
  - Users can still write/annotate over or around photos with PencilKit ink (ink renders above photos so users can mark up pictures naturally).
- **Camera Permissions:** Properly requests `NSCameraUsageDescription`; if denied, presents a friendly alert with a direct button to open iOS Settings.

**Acceptance Criteria:**
- [ ] In Photo mode, dragging on the canvas renders a clear preview rectangle at the exact drop location.
- [ ] User can pick an existing photo from the Photo Library and see it rendered in the drawn area.
- [ ] User can take a new photo using the Camera on a physical device and see it rendered in the drawn area.
- [ ] Canceling the picker leaves no ghost placeholder behind.
- [ ] Placed photos can be repositioned, resized, deleted, and annotated over with ink.

---

### 4.5 Making a "Cut" (`REQ-05`)

**User Story:**  
As a user, I want to make a "cut" when I'm done with a note so that it is saved and a brand-new endless note begins immediately.

**Requirements:**
- A **Cut** ends the active note, archives it into the Saved Notes list, and creates a fresh, empty endless note as the new active note.
- **Two ways to trigger a Cut:**
  1. **Toolbar Scissors Button** (always accessible in the top toolbar — primary, discoverable trigger).
  2. **Horizontal Slice Gesture** (a deliberate horizontal swipe across the canvas in Cut/Select mode or via a dedicated edge/two-finger horizontal slice gesture — designed so it never conflicts with normal handwriting strokes).
     - *Gesture safety rule:* During normal handwriting (Draw mode), horizontal strokes are just ink (e.g., underlining or crossing out text). Therefore, the horizontal slice gesture operates cleanly either as a **two-finger horizontal swipe across the canvas** (works from any mode without conflicting with Apple Pencil or single-finger writing) or when tapping a quick **Slice** affordance, paired with a crisp animated dashed cut-line visual feedback.
- **Empty Note Guard:** If the active note is completely empty (no ink strokes, no text blocks, no photos), triggering Cut shows a brief subtle message ("Nothing to cut yet") instead of creating empty clutter notes.
- **Feedback:** Performing a Cut triggers subtle haptic feedback (`UIImpactFeedbackGenerator`), a clean sheet-separation transition animation, and a brief toast ("Note saved — new note started") with an optional quick **Undo Cut** action for a few seconds in case of accidental tap.
- **Auto-Metadata on Cut:**
  - `createdAt` and `cutAt` / `updatedAt` timestamps are stored.
  - Auto-generated title uses the first non-empty line of typed text if present, otherwise a clean formatted date/time label (e.g., `Dec 11, 2026 · 19:53`).
  - A preview thumbnail image of the top portion of the note is rendered and saved for fast browsing in the Notes Drawer.

**Acceptance Criteria:**
- [ ] Tapping the Scissors button saves the active note and opens a brand-new blank endless note.
- [ ] Performing the horizontal slice gesture triggers the same Cut workflow with visual cut-line feedback.
- [ ] Attempting to cut an empty note does not create empty entries in Saved Notes.
- [ ] Saved note immediately appears at the top of the Saved Notes drawer with a preview thumbnail and timestamp.

---

### 4.6 Saved Notes Drawer / Sidebar (`REQ-06`)

**User Story:**  
As a user, I want to access, view, edit, rename, and delete my previously cut notes at any time.

**Requirements:**
- Accessible via a sidebar/drawer button in the top-left of the toolbar (and swipe-from-left-edge where appropriate).
  - **iPhone:** Slide-over sheet / drawer.
  - **iPad:** Collapsible left sidebar (`NavigationSplitView` or overlay drawer) that stays out of the way when writing.
- Clearly distinguishes between:
  - **Active Note** (pinned at top with a subtle "Current" indicator so the user can always jump back to their live endless sheet).
  - **Saved (Cut) Notes** (sorted newest-first by cut/updated timestamp).
- Each saved note row displays:
  - Rendered canvas thumbnail preview
  - Note title (editable via context menu → Rename)
  - Date/time stamp and subtle badges if it contains photos/text/ink
- **Viewing & Editing Saved Notes:**
  - Tapping a saved note opens it in the full canvas editor with all original ink, text blocks, and photos fully editable.
  - Changes to a saved note autosave directly back to that note without displacing the current Active Note.
  - A clear "Back to Current Note" / drawer switch returns to the active endless note.
- **Deleting Notes:**
  - Swipe-to-delete or context menu → Delete with a confirmation prompt (removes the note folder and all associated images from disk).

**Acceptance Criteria:**
- [ ] User can open the drawer and see both the Active Note and all previously cut notes.
- [ ] Opening a saved note restores all ink strokes, text blocks, and photos in their exact positions and sizes.
- [ ] Edits to a saved note persist across app restarts.
- [ ] User can rename and delete saved notes cleanly.

---

### 4.7 Local Persistence & Data Integrity (`REQ-07`)

**Requirements:**
- All data is stored locally on-device in the app's Application Support directory (no account, no server, offline-first).
- Autosave triggers automatically after ink strokes finish, text edits pause/end, photos are placed/modified, and whenever the app moves to the background (`scenePhase == .background`).
- Photos are stored as compressed JPEG/HEIC files inside each note's package directory (resized sensibly if gigantic, e.g., max `2400 px` long edge, to keep memory and storage fast while preserving crisp visual quality).
- Atomic file writes prevent data corruption if the app is terminated unexpectedly.

---

## 5. UX & Toolbar Layout Summary

### Main Workspace Chrome (Minimalist)
Keep canvas space maximal and controls lightweight:

- **Top Toolbar (Compact Floating / Navigation Bar):**
  - Left: **Notes Drawer** button (`sidebar.left`), **Note Title / Active Badge** (subtle)
  - Center (Mode Switcher): **Draw** (`pencil.tip`), **Text** (`textbox`), **Photo** (`photo.badge.plus`), **Select/Pan** (`hand.point.up.left`)
  - Right: **Undo**, **Redo**, **Cut** (`scissors`)
- **Bottom / Floating:** Native PencilKit `PKToolPicker` (only visible in **Draw** mode).

---

## 6. Non-Functional Requirements

| Category | Requirement |
| --- | --- |
| **Performance** | 60–120 fps scrolling & PencilKit ink latency; lazy thumbnail loading in Notes Drawer; image downsampling for display to keep memory bounded even with 10+ photos in a long note. |
| **Privacy & Permissions** | `NSCameraUsageDescription` clearly explains taking photos to place on notes. `PhotosPicker` preserves system privacy without requesting full Photo Library access. `ITSAppUsesNonExemptEncryption = NO` declared in `Info.plist`. |
| **Accessibility** | All toolbar buttons have VoiceOver accessibility labels and hints; supports Dynamic Type for UI chrome and standard text block sizing. |
| **Reliability** | Zero third-party runtime dependencies in v1 (100% Apple first-party frameworks) for maximum stability and fast CI builds. |

---

## 7. Out of Scope for v1 (Post-v1 Roadmap)

To ship a fast, reliable TestFlight v1, the following are explicitly deferred to future iterations:

- **v1.1 — Polish & Export:** Export note as PDF / PNG image, paper backgrounds (blank, dot grid, ruled), dark mode canvas option, photo rotation & cropping.
- **v1.2 — Organization & Search:** Full-text search across typed text + on-device Vision OCR search across handwriting, tags/folders, pinning/favoriting notes.
- **v1.3 — Sync & Backup:** iCloud / CloudKit sync across iPhone & iPad, backup/export archive.
- **v2.0 — Smart Features:** Shape recognition (auto-detect drawn photo frames), audio recordings attached to notes, AI note summarization.

---

## 8. Open Product Owner Inputs

Before triggering the first TestFlight upload, Engineering needs the following from the Product Owner:

| Item | Value / Status | Where Used |
| --- | --- | --- |
| **Bundle Identifier** | *Pending PO input* (e.g., `com.pmaxai.opennotebook`) | `project.yml`, `Info.plist`, TestFlight CI |
| **App Display Name** | *Pending PO confirmation* (default: `OpenNotebook`) | Home Screen icon label |
| **App Icon** | *Engineering can generate a clean v1 vector/PNG icon or use PO asset* | `Assets.xcassets/AppIcon.appiconset` |
| **GitHub Actions Secrets** | *PO to configure in GitHub Repo Settings* | See [docs/TESTFLIGHT_SETUP.md](TESTFLIGHT_SETUP.md) |
