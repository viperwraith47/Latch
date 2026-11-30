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
- Summon the library from any app with a system-wide hotkey (default **⌘⇧ Space**, configurable and disableable in Settings). Uses Carbon's `RegisterEventHotKey`; no Accessibility or Input Monitoring permission is required.
- Empty library, no-results, no-selection, missing-clipboard, and failure states.
- Native menus, window restoration, light/dark appearance, VoiceOver labels, and standard accessibility behavior.

### Deliberate v1 boundaries

Latch supports text only. It does not passively monitor the clipboard, retain an unlimited history, support images/files, sync between devices, or require Accessibility permission. It has no networking, analytics, account, third-party package, or paid service.

Copying clears the current pasteboard contents and replaces them with the saved plain text. Saving the exact same text again reuses its item rather than creating a duplicate.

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

For an unsigned local build, **Sign to Run Locally** is sufficient for clipboard and persistence. Launch at Login requires a signed app bundle and can require approval in **System Settings > General > Login Items & Extensions**. For distribution, use your Apple development signing, then archive and notarize normally; this project does not include a release pipeline.

Clone the repository, open `Latch.xcodeproj`, and choose the shared **Latch** scheme. The project has no package resolution or code-generation step. Keep the existing target membership: app files belong to **Latch**, and test files belong only to **LatchTests**. `Info.plist` and `Latch.entitlements` are configuration files, not compiled sources or resources.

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
| `Latch/Support/AppFocus.swift` | Focus identifiers for the library, shelf search and keyboard-selected results |
| `Latch/Support/InterfaceStatus.swift` | Temporary inline feedback and AppKit-backed VoiceOver announcements |

### Data and services

| Path | Responsibility |
| --- | --- |
| `Latch/Models/SavedClip.swift` | SwiftData model and deterministic pinned/recent ordering |
| `Latch/Services/ClipStore.swift` | Shared observable store, save/edit/pin/copy/delete, validation, persistence errors |
| `Latch/Services/ClipboardService.swift` | NSPasteboard adapter and explicit read/write failures |
| `Latch/Support/ClipFiltering.swift` | Search, blank validation, title generation, filtering and ordering |
| `Latch/Support/AlertMessage.swift` | Identifiable, user-facing LocalizedError presentation |
| `Latch/Support/LaunchAtLogin.swift` | SMAppService status, registration, unregistration, approval errors |
| `Latch/Support/GlobalHotkey.swift` | Carbon-based system-wide summon hotkey, configurable combo, window routing |

### Interface

| Path | Responsibility |
| --- | --- |
| `Latch/Views/LibraryView.swift` | Native three-column library, filters, search, selection, commands, drops, deletion confirmation |
| `Latch/Views/ClipDetailView.swift` | Read/select saved text, copy, edit, pin and delete controls |
| `Latch/Views/ClipEditorSheet.swift` | Safe create/edit sheet with validation and accessible fields |
| `Latch/Views/MenuBarView.swift` | Searchable quick-copy shelf, pin, save, open library and Settings |
| `Latch/Views/SettingsView.swift` | Native grouped settings form, login control, global-shortcut recorder, privacy behavior |

### Tests and configuration

| Path | Responsibility |
| --- | --- |
| `LatchTests/ClipFilteringTests.swift` | Whitespace, title, search, sort and filter logic |
| `LatchTests/ClipStoreTests.swift` | SwiftData-backed core operations, duplicate handling and reloads |
| `LatchTests/ClipboardServiceTests.swift` | Clipboard read/write success and failure paths |
| `LatchTests/TestDoubles.swift` | In-memory clipboard and store construction |
| `Latch/Resources/Info.plist` | Minimal native app metadata |
| `Latch/Latch.entitlements` | App Sandbox; no network access |
| `Latch/Resources/Assets.xcassets/` | Native app icon catalog; programmatically rendered "clipboard shelf" icon for all macOS sizes |
| `Latch.xcodeproj/xcshareddata/xcschemes/Latch.xcscheme` | Shared build/run/test scheme |

## Architecture

`ClipStore` is created once in `LatchApp` and injected by environment into both scenes. It owns the SwiftData `ModelContainer` and main-actor `ModelContext`. Every mutation validates input, saves, then reloads a sorted snapshot of `SavedClip` values. SwiftUI observes that snapshot; there is no second menu-bar database.

Text editing uses `ClipDraft` values, not live bindings to persisted models. Selection or cancellation cannot silently modify a saved item. Editing an item deleted in another surface recreates it as a new saved item rather than failing silently.

`ClipboardService` isolates AppKit's `NSPasteboard`. It verifies `setString` succeeds before the store updates `lastUsedAt`. The test double can fail writes, verifying that the UI never receives a false success. Once a clipboard write succeeds, usage tracking is best-effort: a metadata-save failure cannot turn that successful copy into a false failure. `SMAppService` handles Launch at Login; no launch agent or privileged helper is installed.

The global summon shortcut registers once at launch via `RegisterEventHotKey`. Pressing it brings the library window to the front (or hides it if it is already key); if the window was closed it is reopened. The combination is stored in `UserDefaults` and can be changed or disabled in Settings. Because the hotkey is a Carbon registration rather than a keyboard monitor, it needs no Accessibility or Input Monitoring permission.

### Liquid Glass

- `NavigationSplitView`, native toolbar, standard sidebar, sheets and grouped Form use the system's Tahoe appearance.
- Primary actions use `.glassProminent`; secondary glass controls use `.glass`.
- The menu-bar's three compact navigation controls are grouped in `GlassEffectContainer` and use `.glassEffect(.regular, in: .circle)`.
- Search supports Down Arrow into the shelf, Up/Down between results, Return to copy, and Escape to return to search or clear the query. Focused results use semantic selection colors; highlighting a result never writes to the clipboard.
- Success feedback is temporary and scoped to the affected item. Copy, save, pin, delete, and error outcomes also produce VoiceOver announcements.
- When Reduce Transparency is enabled, the custom menu-bar glass uses `.identity`; system chrome retains its own automatic accessibility adaptation.
- Lists, saved text and the editor stay on opaque content backgrounds—never on glass.

## Error handling and privacy

Invalid text, absent clipboard text, failed clipboard writes, unavailable login status/approval, and SwiftData failures produce readable errors. Delete requires confirmation. An unopened or corrupt persistent store shows a recovery screen instead of erasing data. Save/rollback logic preserves the previous in-memory values when persistence reports a failure.

Saved text is persisted by SwiftData in the app's sandboxed application-support container. Settings use `UserDefaults`. Latch adds no app-managed encryption; saved text has only the protection provided by the Mac, its account, disk encryption, and backups. Avoid saving secrets or other sensitive text that should not remain on that Mac.

Delete individual items from the library. Removing the app does not guarantee deletion of its sandboxed data or copies in backups. A persistent-store recovery screen never silently erases the library.

No Info.plist privacy usage keys are required because Latch does not monitor input, access protected files, or use Automation APIs. The optional global summon shortcut uses Carbon's legacy hotkey API, which needs no Accessibility or Input Monitoring permission and works inside the sandbox.

## License

No license has been selected yet. All rights remain reserved; the source is not offered for reuse, modification, or redistribution until the owner adds an explicit license.

## Manual verification checklist

On 2026-11-30, all 14 tests passed and the Debug and Release configurations built successfully using the verified toolchain above. These checks cover compilation and the isolated unit tests; they are not a signed, notarized distribution or a claim of visual, accessibility, or macOS 26 runtime verification. The source still uses the default system app icon. Run these checks in an unlocked macOS session before shipping:

1. Launch with an empty library. Confirm guidance appears in the collection and detail columns and the menu-bar shelf.
2. Copy known synthetic text in another app. Use **⌘N**, confirm a saved item appears, then save the identical text and confirm no duplicate.
3. Use **⇧⌘N** to create multiline text. Cancel once and confirm nothing saves; create it again and Save.
4. Edit the name and text. Switch selection while editing; reopen and confirm unsaved edits did not leak into the item.
5. Search title and full text, clear search, pin/unpin, and check Pinned. Confirm sort order after copying an older item.
6. Verify Copy writes only when explicitly requested, including the menu-bar shelf. Use drag-out and text drop in both directions.
7. Delete once with Cancel and once with Delete. Confirm selection moves to a valid item and persists correctly after relaunch.
8. Exercise every shortcut: **⌘N**, **⇧⌘N**, **⌘F**, **⌘Return**, **⌘P**, **⌘Delete**, and **⌘,**. Confirm standard **⌘C/⌘V** still edit text. Then, with the global shortcut on, press **⌘⇧ Space** from another app to confirm the library comes to the front (and again to hide it). In Settings, record a different combination and confirm it works and persists across relaunch; disable it and confirm it stops responding.
9. Open the shelf, create/edit from the shelf, return to the library, and confirm both surfaces share changes.
10. Toggle Launch at Login. If macOS requests approval, use the Settings button to open Login Items & Extensions; verify off removes registration.
11. Test light and dark appearance, Reduce Transparency, Increased Contrast, and Reduce Motion in System Settings. Confirm custom glass falls back and content remains opaque/legible.
12. Navigate with VoiceOver and keyboard only. Check labels, values, pin state, icon-only actions, sheet focus, confirmation Cancel, and error messages. In the shelf, start in Search, press Down Arrow, move through results with the arrow keys, copy with Return, and use Escape to return to Search. Confirm that Copy, Pin, and Delete menu commands are unavailable with no selection and that feedback is announced.
13. Resize to the minimum, maximize, close/reopen the window, and test long names/multiline text. Confirm standard window restoration and no content overlap.
14. Use the macOS 26 SDK/runtime for the oldest supported system when available. The supplied build was compiled against a newer macOS 27 SDK with a macOS 26 deployment target; that does not substitute for a physical macOS 26 runtime test.

## Troubleshooting

- **Login toggle reports approval required:** open Login Items & Extensions from Settings, approve Latch, then retry.
- **Clipboard contains no text:** copy plain text, not an image or file-only item; choose Save Clipboard again.
- **Blank text cannot be saved:** enter at least one non-whitespace character. Leading/trailing whitespace and newlines in valid text are preserved.
- **Build using a different Xcode location:** set `DEVELOPER_DIR` to that bundle's `Contents/Developer` directory.
- **Command-line signing issue:** use `CODE_SIGNING_ALLOWED=NO` for compile/tests, or configure your team and unique bundle identifier in Xcode.
