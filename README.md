# Latch

Latch is a native macOS clipboard shelf for text you deliberately want to keep. It combines a full library window with a compact menu-bar extra. It is not an always-on clipboard history: Latch reads the clipboard only when you choose **Save Clipboard**.

## Features

- Save the current plain-text clipboard with **⌘N**, the toolbar, or the menu-bar shelf.
- Write or paste an item directly with **⇧⌘N**; edit names and text in a focused sheet.
- Search names and full text case- and diacritic-insensitively with **⌘F**.
- Pin important items, browse All Items or Pinned, and sort by recent use.
- Copy explicitly with **⌘Return** or a Copy button. Selection alone never writes to the clipboard.
- Drop text into the library and drag saved items out as plain text.
- Delete with **⌘Delete**, including a confirmation and Cancel.
- Share the same SwiftData library between the main window and menu-bar extra.
- Optionally register the signed app to launch at login.
- Empty library, no-results, no-selection, missing-clipboard, and failure states.
- Native menus, window restoration, light/dark appearance, VoiceOver labels, and standard accessibility behavior.

### Deliberate v1 boundaries

Latch supports text only. It does not passively monitor the clipboard, retain an unlimited history, support images/files, sync between devices, or require Accessibility permission. It has no networking, analytics, account, third-party package, or paid service.

Copying replaces the clipboard's plain-text representation. Latch does not attempt to preserve unrelated representations on the pasteboard. Saving the exact same text again reuses its item rather than creating a duplicate.

## Requirements

- macOS 26 Tahoe or later
- Xcode 26 or later with a macOS 26-or-later SDK
- Swift 6 language mode (the supplied project uses Swift 6 and complete strict concurrency)

Verified locally with **Xcode 27.0 beta 5 (27A5237l), Swift 6.4, macOS 27.0 SDK**, targeting **macOS 26.0**. The source uses only APIs available in macOS 26; it does not require macOS 27.

## Open, build, run

### Supplied Xcode project (recommended)

1. Open `Latch.xcodeproj` in Xcode 26 or later.
2. Select the **Latch** scheme and **My Mac**.
3. Under the Latch target's **Signing & Capabilities**, choose your development team for normal running. The included bundle identifier is `com.latch.app`; change it if your signing setup needs a unique identifier.
4. Press **⌘R**.

The project already includes the shared scheme, Swift 6 settings, macOS 26 deployment target, sandbox, Info.plist, assets, and unit-test target. There are no packages to resolve.

For an unsigned local build, **Sign to Run Locally** is sufficient for clipboard and persistence. Launch at Login requires a signed app bundle and can require approval in **System Settings > General > Login Items & Extensions**. For a drag-to-Applications disk image, use `build.sh` below; a public release requires Developer ID signing and notarization.

## Build a DMG

Run this from the project directory, or invoke `build.sh` using its full path. The script locates the supplied Xcode project and uses full Xcode, including a standard `Xcode.app`, `Xcode-beta.app`, or versioned Xcode installation. Set `DEVELOPER_DIR` if yours is elsewhere.

```sh
./build.sh
```

The finished local disk image is `dist/Latch-1.0-local.dmg`. Open it and drag **Latch** onto **Applications**. The app is built in Release configuration for both Apple silicon and Intel Macs. No Homebrew, `create-dmg`, or third-party packaging tool is needed. The script checks the app's signature and architectures, verifies the compressed image, mounts it, and checks the app and `/Applications` shortcut. Finder must be available and the desktop unlocked if you want it to arrange the installer window; `--no-layout` skips that cosmetic step without changing the drag shortcut.

The default is an ad-hoc-signed **local** build. macOS Gatekeeper will warn or block it when sent to another Mac; that is expected. Do not treat a `-local.dmg` as a public release or advise recipients to bypass security prompts.

### Share a notarized DMG

To create `dist/Latch-1.0.dmg` that passes normal Gatekeeper checks on other Macs, you need a paid Apple Developer Program membership and a **Developer ID Application** certificate. An **Apple Development** certificate is not enough. Set up the credentials once:

1. In Xcode, open **Settings > Accounts**, select your team, choose **Manage Certificates**, then **+ > Developer ID**. Keep that certificate and its private key in your login Keychain.
2. In Terminal, run the following command to store your Apple ID, app-specific password, and team ID in Keychain. Create an app-specific password at [appleid.apple.com](https://appleid.apple.com); never put that password in the script or repository.

   ```sh
   xcrun notarytool store-credentials LatchNotary
   ```

3. Build the release, substituting your Apple Developer Team ID:

   ```sh
   ./build.sh --release --team-id ABCDE12345
   ```

This mode requires the Developer ID certificate, signs the app with hardened runtime, builds a universal app, signs and notarizes the DMG with Apple's Notary service, staples the ticket, and verifies it after mounting. It fails rather than silently producing an unnotarized release. The upload goes directly to Apple for notarization; the script does **not** upload the DMG to GitHub or any public hosting service. Share the resulting `.dmg` yourself, or publish it deliberately as a release asset. Rebuilding the same version needs `--force`; the previous file is replaced only after a successful build.

For automated builds, instead of a Keychain profile set all three environment variables: `APP_STORE_CONNECT_API_KEY_PATH`, `APP_STORE_CONNECT_API_KEY_ID`, and `APP_STORE_CONNECT_API_ISSUER_ID`. Use an App Store Connect API key that permits notarization and keep its `.p8` file outside the repository. `--notary-profile NAME` selects a different Keychain profile. Run `./build.sh --help` for custom identity, output, and environment options.
### Create an Xcode project and drop in the files

If you prefer a fresh project:

1. In Xcode, choose **File > New > Project > macOS > App**.
2. Set Product Name to **Latch**, Interface to **SwiftUI**, Language to **Swift**, and Testing System to **Swift Testing**. Save the project outside the supplied `Latch` source directory.
3. Set the app's Deployment Target to **macOS 26.0**, and `SWIFT_VERSION` to **6.0** under Build Settings.
4. Remove the template's `ContentView.swift` and app-entry Swift file. Add every `.swift` file under the supplied `Latch/` directory to the **Latch app target**, keeping the folder group structure. Add every `.swift` file under `LatchTests/` to the **LatchTests target only**.
5. Add `Latch/Resources/Assets.xcassets` to the app target's resources. Set **Asset Catalog App Icon Set Name** to `AppIcon`.
6. Set **Info.plist File** to `Latch/Resources/Info.plist`, or reproduce its keys in Signing & Capabilities' custom Info properties. Set `CFBundleDisplayName` to `Latch` and `LSApplicationCategoryType` to `public.app-category.productivity` if generating Info automatically. Do not add `UIDesignRequiresCompatibility`.
7. Set **Code Signing Entitlements** to `Latch/Latch.entitlements`, and enable **App Sandbox** in Signing & Capabilities. The only required entitlement is `com.apple.security.app-sandbox = YES`. Do not add network, automation, Accessibility, or file-access entitlements.
8. Enable **Hardened Runtime** for a signed build. Select your development team and set a unique bundle identifier. No additional capability or background mode is required.
9. In the test target, set the host application to Latch, or use Xcode's default **Host Application** setting for the app. Ensure `@testable import Latch` matches the app module name.
10. Create a shared scheme containing the app target and the test target if Xcode has not already done so, then press **⌘R**.

Do not add the test files to the application target, or the Info.plist/entitlements to Compile Sources. `Info.plist` and `Latch.entitlements` are configuration files, not resource files.

## Run tests

In Xcode, press **⌘U**, or choose **Product > Test** with the Latch scheme selected.

Command line, substituting your Xcode path:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer \
xcodebuild test \
  -project Latch.xcodeproj \
  -scheme Latch \
  -configuration Debug \
  -destination 'platform=macOS' \
  CODE_SIGNING_ALLOWED=NO
```

The 14 Swift Testing tests use an in-memory SwiftData container and a clipboard double. They never read or overwrite your real clipboard and do not use your on-disk library.

## Source files

### App and scenes

| Path | Responsibility |
| --- | --- |
| `Latch/LatchApp.swift` | `@main` app, WindowGroup, MenuBarExtra, Settings scene, menus, startup failure handling |
| `Latch/Support/LibraryActions.swift` | Focus-scoped command actions and shared editor routing |
| `Latch/Support/AppFocus.swift` | Focus identifiers for the library and menu-bar search fields |

### Data and services

| Path | Responsibility |
| --- | --- |
| `Latch/Models/SavedClip.swift` | SwiftData model and deterministic pinned/recent ordering |
| `Latch/Services/ClipStore.swift` | Shared observable store, save/edit/pin/copy/delete, validation, persistence errors |
| `Latch/Services/ClipboardService.swift` | NSPasteboard adapter and explicit read/write failures |
| `Latch/Support/ClipFiltering.swift` | Search, blank validation, title generation, filtering and ordering |
| `Latch/Support/AlertMessage.swift` | Identifiable, user-facing LocalizedError presentation |
| `Latch/Support/LaunchAtLogin.swift` | SMAppService status, registration, unregistration, approval errors |

### Interface

| Path | Responsibility |
| --- | --- |
| `Latch/Views/LibraryView.swift` | Native three-column library, filters, search, selection, commands, drops, deletion confirmation |
| `Latch/Views/ClipDetailView.swift` | Read/select saved text, copy, edit, pin and delete controls |
| `Latch/Views/ClipEditorSheet.swift` | Safe create/edit sheet with validation and accessible fields |
| `Latch/Views/MenuBarView.swift` | Searchable quick-copy shelf, pin, save, open library and Settings |
| `Latch/Views/SettingsView.swift` | Native grouped settings form, login control, privacy behavior |

### Tests and configuration

| Path | Responsibility |
| --- | --- |
| `LatchTests/ClipFilteringTests.swift` | Whitespace, title, search, sort and filter logic |
| `LatchTests/ClipStoreTests.swift` | SwiftData-backed core operations, duplicate handling and reloads |
| `LatchTests/ClipboardServiceTests.swift` | Clipboard read/write success and failure paths |
| `LatchTests/TestDoubles.swift` | In-memory clipboard and store construction |
| `Latch/Resources/Info.plist` | Minimal native app metadata |
| `Latch/Latch.entitlements` | App Sandbox; no network access |
| `Latch/Resources/Assets.xcassets/` | App icon catalog; default system icon until custom icon art is supplied |
| `Latch.xcodeproj/xcshareddata/xcschemes/Latch.xcscheme` | Shared build/run/test scheme |

## Architecture

`ClipStore` is created once in `LatchApp` and injected by environment into both scenes. It owns the SwiftData `ModelContainer` and main-actor `ModelContext`. Every mutation validates input, saves, then reloads a sorted snapshot of `SavedClip` values. SwiftUI observes that snapshot; there is no second menu-bar database.

Text editing uses `ClipDraft` values, not live bindings to persisted models. Selection or cancellation cannot silently modify a saved item. Editing an item deleted in another surface recreates it as a new saved item rather than failing silently.

`ClipboardService` isolates AppKit's `NSPasteboard`. It verifies `setString` succeeds before the store updates `lastUsedAt`. The test double can fail writes, verifying that the UI never receives a false success. Once a clipboard write succeeds, usage tracking is best-effort: a metadata-save failure cannot turn that successful copy into a false failure. `SMAppService` handles Launch at Login; no launch agent or privileged helper is installed.

### Liquid Glass

- `NavigationSplitView`, native toolbar, standard sidebar, sheets and grouped Form use the system's Tahoe appearance.
- Primary actions use `.glassProminent`; secondary glass controls use `.glass`.
- The menu-bar's three compact navigation controls are grouped in `GlassEffectContainer` and use `.glassEffect(.regular, in: .circle)`.
- When Reduce Transparency is enabled, the custom menu-bar glass uses `.identity`; system chrome retains its own automatic accessibility adaptation.
- Lists, saved text and the editor stay on opaque content backgrounds—never on glass.

## Error handling and privacy

Invalid text, absent clipboard text, failed clipboard writes, unavailable login status/approval, and SwiftData failures produce readable errors. Delete requires confirmation. An unopened or corrupt persistent store shows a recovery screen instead of erasing data. Save/rollback logic preserves the previous in-memory values when persistence reports a failure.

Saved text is persisted by SwiftData in the app's sandboxed application-support container. Settings use `UserDefaults`. No Info.plist privacy usage keys are required because Latch does not monitor input, access protected files, or use Automation APIs. The optional menu-bar feature uses no global keyboard monitor.

## Manual verification checklist

Automated tests and the signed build pass. Interactive verification was attempted on the build machine, but its screen was locked; no attempt was made to unlock it. Run these checks in your unlocked macOS session before shipping:

1. Launch with an empty library. Confirm guidance appears in the collection and detail columns and the menu-bar shelf.
2. Copy known synthetic text in another app. Use **⌘N**, confirm a saved item appears, then save the identical text and confirm no duplicate.
3. Use **⇧⌘N** to create multiline text. Cancel once and confirm nothing saves; create it again and Save.
4. Edit the name and text. Switch selection while editing; reopen and confirm unsaved edits did not leak into the item.
5. Search title and full text, clear search, pin/unpin, and check Pinned. Confirm sort order after copying an older item.
6. Verify Copy writes only when explicitly requested, including the menu-bar shelf. Use drag-out and text drop in both directions.
7. Delete once with Cancel and once with Delete. Confirm selection moves to a valid item and persists correctly after relaunch.
8. Exercise every shortcut: **⌘N**, **⇧⌘N**, **⌘F**, **⌘Return**, **⌘P**, **⌘Delete**, and **⌘,**. Confirm standard **⌘C/⌘V** still edit text.
9. Open the shelf, create/edit from the shelf, return to the library, and confirm both surfaces share changes.
10. Toggle Launch at Login. If macOS requests approval, use the Settings button to open Login Items & Extensions; verify off removes registration.
11. Test light and dark appearance, Reduce Transparency, Increased Contrast, and Reduce Motion in System Settings. Confirm custom glass falls back and content remains opaque/legible.
12. Navigate with VoiceOver and keyboard only. Check labels, values, pin state, icon-only actions, sheet focus, confirmation Cancel, and error messages.
13. Resize to the minimum, maximize, close/reopen the window, and test long names/multiline text. Confirm standard window restoration and no content overlap.
14. Use the macOS 26 SDK/runtime for the oldest supported system when available. The supplied build was compiled against a newer macOS 27 SDK with a macOS 26 deployment target; that does not substitute for a physical macOS 26 runtime test.

## Troubleshooting

- **Login toggle reports approval required:** open Login Items & Extensions from Settings, approve Latch, then retry.
- **Clipboard contains no text:** copy plain text, not an image or file-only item; choose Save Clipboard again.
- **Blank text cannot be saved:** enter at least one non-whitespace character. Leading/trailing whitespace and newlines in valid text are preserved.
- **Build using a different Xcode location:** set `DEVELOPER_DIR` to that bundle's `Contents/Developer` directory.
- **Command-line signing issue:** use `CODE_SIGNING_ALLOWED=NO` for compile/tests, or configure your team and unique bundle identifier in Xcode.

**Tags:** `swift`, `swiftui`, `macos`, `clipboard`, `menubar`, `offline`
