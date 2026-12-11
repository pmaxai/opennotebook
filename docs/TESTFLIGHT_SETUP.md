# OpenNotebook — TestFlight & CI/CD Setup Guide

**Last Updated:** 2026-12-11  
**Signing Method:** Apple Cloud Signing (Cloud-Managed Distribution Certificate via App Store Connect API Key)

---

## 1. Overview

OpenNotebook builds, tests, signs, and deploys to **TestFlight** entirely via **GitHub Actions** on Apple Silicon macOS runners—no local Mac or manual `.p12` certificate exports required.

### Why Apple Cloud Signing?
Apple's Cloud-Managed Certificates (supported in `xcodebuild` via App Store Connect API keys) eliminate:
- Exporting and base64-encoding `.p12` distribution certificates
- Yearly manual certificate renewals and provisioning profile rotations
- Hitting Apple's active Development certificate cap on ephemeral CI runners

How our pipeline achieves this cleanly:
1. **`xcodebuild archive`** runs with `CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO` to produce an unsigned `.xcarchive` (preventing Xcode from minting throwaway Development certificates on every CI run).
2. **`xcodebuild -exportArchive`** runs with `ExportOptions.plist` (`method: app-store-connect`, `destination: upload`, `signingStyle: automatic`) and `-allowProvisioningUpdates` + `-authenticationKeyPath` / `-authenticationKeyID` / `-authenticationKeyIssuerID`. Apple signs the build in the cloud and uploads it directly to App Store Connect / TestFlight.

---

## 2. Product Owner Setup Checklist (One-Time)

### Step 1: Verify App Store Connect API Key Role
In **App Store Connect → Users and Access → Integrations → App Store Connect API (Team Keys)**:
- Ensure your API key has the **Admin** role (required for Cloud Signing to request cloud-managed distribution signing & provisioning automatically).
- Keep these three values handy:
  1. **Issuer ID** (UUID format, shown at the top of the Keys page)
  2. **Key ID** (10-character ID next to your key)
  3. **`.p8` Private Key file** (`AuthKey_<KEY_ID>.p8`)

### Step 2: Confirm Bundle ID & App Record
- Confirm the **Bundle Identifier** registered in Apple Developer Portal and linked to the app record in App Store Connect (share this Bundle ID with Engineering so it is wired into `project.yml`).
- In App Store Connect → Your App → **TestFlight**, set up an **Internal Testing** group (e.g., "Product Owner / Core Team") so newly uploaded builds become installable in TestFlight within minutes after Apple processing completes.

### Step 3: Add GitHub Repository Secrets
In GitHub, navigate to **`pmaxai/opennotebook` → Settings → Secrets and variables → Actions → New repository secret** and add these **4 secrets**:

| Secret Name | Value | Notes |
| --- | --- | --- |
| `APPLE_TEAM_ID` | Your 10-character Apple Developer Team ID | Found at developer.apple.com → Membership Details |
| `APP_STORE_CONNECT_ISSUER_ID` | Your App Store Connect Issuer ID (UUID) | From App Store Connect → Integrations → Keys |
| `APP_STORE_CONNECT_API_KEY_ID` | Your 10-character API Key ID | e.g., `AB12CD34EF` |
| `APP_STORE_CONNECT_API_KEY_P8` | Full contents of your `AuthKey_XXXX.p8` file | Paste the raw text including `-----BEGIN PRIVATE KEY-----` and `-----END PRIVATE KEY-----` (or base64; workflow handles raw PEM cleanly) |

> **Security Note:** Never paste `.p8` private keys or secrets into chat messages, issues, or committed files. Add them only in GitHub Repository Secrets.

---

## 3. Automated Workflows

### 3.1 Continuous Integration (`.github/workflows/ci.yml`)
- **Triggers:** Every Pull Request and every push to `main`.
- **Steps:**
  1. Checkout repository on `macos-latest`.
  2. Install `xcodegen` via Homebrew and run `xcodegen generate`.
  3. Build app and run all unit tests on iOS Simulator (`xcodebuild test`).
- **Signing required:** None (Simulator build).

### 3.2 TestFlight Deployment (`.github/workflows/testflight.yml`)
- **Triggers:**
  - Manual trigger via GitHub Actions → **Deploy to TestFlight** → **Run workflow** (with optional marketing version input, default from `project.yml`).
  - Automatic on version tags matching `v*` (e.g., `v1.0.0-beta.1`).
- **Build Numbering:** Automatically sets `CURRENT_PROJECT_VERSION` to `${{ github.run_number }}` (monotonically increasing, never collides in TestFlight).
- **Export Compliance:** `Info.plist` sets `ITSAppUsesNonExemptEncryption = false` (OpenNotebook uses no custom encryption), allowing builds to skip the manual App Store Connect export compliance prompt.
- **Steps:**
  1. Run unit tests on iOS Simulator (gate).
  2. Generate `OpenNotebook.xcodeproj` via XcodeGen with release build number.
  3. Archive unsigned (`xcodebuild archive ... CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO`).
  4. Write temporary `AuthKey_<KEY_ID>.p8` and `ExportOptions.plist` inside `$RUNNER_TEMP`.
  5. Export & upload via `xcodebuild -exportArchive` with Cloud Signing (`-allowProvisioningUpdates`).
  6. Clean up temporary key files (always runs, even on failure).

---

## 4. Troubleshooting Common TestFlight Issues

| Error / Symptom | Likely Cause | Resolution |
| --- | --- | --- |
| `No eligible profiles` or `Cloud signing failed` | API Key lacks **Admin** role, or Bundle ID does not match App Store Connect | Verify API key role is `Admin` and Bundle ID in `project.yml` matches Apple Developer Portal exactly |
| `Redundant Binary Upload` (ITMS-90189) | Build number already exists in App Store Connect | Workflow uses `github.run_number`; if migrating from higher manual build numbers, add a build-number offset in `testflight.yml` |
| `Missing Compliance` in TestFlight | `ITSAppUsesNonExemptEncryption` missing in `Info.plist` | Already set to `false` in `OpenNotebook/Resources/Info.plist` |
| `Invalid .p8 key` | Whitespace or truncated PEM copied into secret | Re-copy the complete contents of `AuthKey_<ID>.p8` including BEGIN/END lines into `APP_STORE_CONNECT_API_KEY_P8` |
| `Missing Purpose String` (ITMS-90683) | Missing `NSCameraUsageDescription` | Already included in `OpenNotebook/Resources/Info.plist` |
