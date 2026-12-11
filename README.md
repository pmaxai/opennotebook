# OpenNotebook

An endless, paper-roll-inspired iOS & iPadOS notepad built with native Swift, SwiftUI, and PencilKit.

## Vision

OpenNotebook starts as a focused, distraction-free endless notepad where you can write freely with a keyboard or handwriting, sketch a box to drop in a photo, and make a clean "cut" whenever you want to tear off the current note, archive it, and begin a fresh sheet.

## v1 Core Features

- **Endless Vertical Canvas**: Smoothly expands downward as you write, sketch, or add media—never interrupts your flow with page breaks.
- **Handwriting & Keyboard Input**: Native PencilKit ink (with Apple Pencil support on iPad and finger drawing on iPhone/iPad) combined with movable, resizable typed text blocks.
- **Draw-to-Place Photos**: Switch to the Photo tool, draw a rectangle anywhere on the canvas, and insert an image from the Photo Library or capture one directly with the Camera.
- **Cut to Archive & Start Fresh**: Trigger a cut via the scissors toolbar button or a horizontal slice gesture across the page to save the current note and immediately begin a brand-new endless note.
- **Saved Notes Drawer**: Browse, reopen, edit, rename, and delete past notes from a clean slide-over drawer/sidebar.

## Tech Stack

- **Platform**: iOS & iPadOS 17.0+ (Universal)
- **Language & UI**: Swift, SwiftUI, UIKit bridges where needed
- **Ink Engine**: PencilKit (`PKCanvasView`, `PKToolPicker`)
- **Media**: `PhotosUI` (`PhotosPicker`) & `UIImagePickerController` (Camera)
- **Project Generation**: XcodeGen (`project.yml`)
- **CI / CD**: GitHub Actions (macOS runner) with Apple Cloud Signing directly to TestFlight

## Project Documentation

| Document | Purpose |
| --- | --- |
| [Product Requirements (`docs/REQUIREMENTS.md`)](docs/REQUIREMENTS.md) | Product vision, v1 scope, user stories, acceptance criteria, UX specs, and roadmap |
| [Technical Architecture (`docs/ARCHITECTURE.md`)](docs/ARCHITECTURE.md) | System architecture, canvas layering model, on-disk storage schema, and testing strategy |
| [TestFlight & CI/CD Setup (`docs/TESTFLIGHT_SETUP.md`)](docs/TESTFLIGHT_SETUP.md) | Automated build/test workflows, GitHub Secrets checklist, and TestFlight release runbook |

## Roles & Development Workflow

- **Product Owner**: Defines requirements, prioritizes features, reviews documentation/PRs, provides App Store Connect metadata & GitHub Secrets, and validates TestFlight builds.
- **Engineering**: Owns all architecture, Swift implementation, automated tests, CI/CD pipelines, and pull requests.

## License

Apache License 2.0 — see [LICENSE](LICENSE).
