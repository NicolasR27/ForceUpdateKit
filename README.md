# ForceUpdateKit

Force-update / minimum-version enforcement for SwiftUI apps in **one line of code**.

- 🚫 **Hard update** — full-screen blocking "Update Required" screen (Liquid Glass, mesh-gradient hero)
- 💬 **Soft update** — dismissible glass banner with Update / Later, with per-version skip
- 🛰 **Two sources** — App Store lookup (zero backend) or a JSON file you host (enables hard blocks)
- 🎨 **Customizable** — bring your own hero image, tint, titles, and button labels — or build fully custom UI on top of `UpdateManager`
- ♿️ Respects Reduce Motion, Dynamic Type, dark mode

Requires **iOS 26+ / macOS 26+**, Swift 6.

## Install — 1, 2, 3

1. In Xcode: **File → Add Package Dependencies…**
2. Paste:
   ```
   https://github.com/NicolasR27/ForceUpdateKit
   ```
3. Add one line to your root view:

```swift
import ForceUpdateKit

@main
struct MyApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .checkForUpdates()   // ← that's it
        }
    }
}
```

That zero-config mode checks the App Store (via the iTunes lookup API, using your app's own bundle ID — no server needed) once per day and shows a dismissible banner when a newer version is live.

## Hard blocks (recommended for production)

The App Store lookup can't tell "nice to have" from "mandatory". To force-block old versions, host a tiny JSON file anywhere (your API, S3, GitHub Pages, Firebase Hosting…):

```json
{
    "minimumVersion": "2.0.0",
    "minimumVersionMessage": "This version is no longer supported. Please update for security fixes.",
    "recommendedVersion": "2.1.0",
    "recommendedVersionMessage": "Update for new features and improvements.",
    "storeURL": "https://apps.apple.com/app/id123456789"
}
```

Then point the modifier at it:

```swift
ContentView()
    .checkForUpdates(configURL: URL(string: "https://example.com/app-config.json")!)
```

- Version **below `minimumVersion`** → full-screen blocking update screen
- Version **below `recommendedVersion`** → dismissible banner (skippable per version)
- Otherwise → nothing

Update the JSON any time to change requirements — no app release needed. Only `minimumVersion` and `minimumVersionMessage` are required.

## Make it yours

Pass an `UpdateAppearance` — your own hero image, tint, and copy:

```swift
ContentView()
    .checkForUpdates(
        configURL: configURL,
        appearance: UpdateAppearance(
            image: Image("update-hero"),        // your illustration
            tint: .orange,
            title: "Time to refresh!",
            updateButtonTitle: "Get the update",
            laterButtonTitle: "Not now"
        )
    )
```

Every field is optional — omit what you don't need. Without a custom image you get the built-in mesh-gradient artwork, tinted to your app's accent color.

### Full custom UI

The modifier is optional. `UpdateManager` is an `@Observable` you can drive yourself, and the built-in views are public:

```swift
@State private var manager = UpdateManager(
    checker: RemoteJSONVersionChecker(url: configURL),
    frequency: .everyLaunch
)

var body: some View {
    MyRootView()
        .task { await manager.checkIfNeeded() }
        .overlay {
            if case .hardUpdate(_, let message, _) = manager.requirement {
                MyOwnBlockingScreen(message: message) { manager.openAppStore() }
            }
        }
}
```

Custom check source? Conform to `VersionChecking` (Firebase Remote Config, your GraphQL API, …):

```swift
struct MyChecker: VersionChecking {
    func checkForUpdate(currentVersion: AppVersion) async throws -> UpdateRequirement { … }
}
```

### Manual check from Settings

Inside the modifier's subtree, the manager is in the environment:

```swift
struct SettingsView: View {
    @Environment(UpdateManager.self) private var updateManager

    var body: some View {
        Button("Check for Updates") {
            Task { await updateManager.checkNow() }
        }
    }
}
```

## Check frequency

```swift
.checkForUpdates(frequency: .everyLaunch)  // or .daily (default), .weekly
```

`checkIfNeeded()` respects the throttle; `checkNow()` always checks.

## Behavior notes

- **Offline / failed check never blocks.** If the request fails, the requirement resets to `.none`. Users are only blocked on a confirmed below-minimum response.
- **Skip is per-version.** Skipping 2.1.0's banner stays quiet until 2.1.1+ ships.
- **App Store lookup limits**: undocumented rate limits and up to ~24 h propagation after a release — prefer `.daily` and the JSON config for anything critical.
- **App Review**: avoid prompting for the exact version currently in review; with the JSON config, only raise `minimumVersion` *after* the new version is live.
- **Development**: the check runs in debug builds too (so you can see it working). If you want it off during development, gate it yourself:

```swift
#if !DEBUG
    .checkForUpdates(configURL: configURL)
#endif
```

## API at a glance

| Type | Role |
|---|---|
| `.checkForUpdates(…)` | One-line View modifier: check + present UI |
| `UpdateManager` | `@Observable` coordinator: `requirement`, `checkNow()`, `skipCurrentUpdate()`, `openAppStore()` |
| `VersionChecking` | Protocol for check sources |
| `RemoteJSONVersionChecker` | Reads your hosted JSON (hard + soft) |
| `AppStoreLookupChecker` | iTunes lookup API (soft only, zero backend) |
| `AppVersion` | Safe semantic-version parsing/comparison |
| `UpdateAppearance` | Image, tint, titles, button labels |
| `ForceUpdateView` / `SoftUpdateBannerView` | The built-in UI, public for reuse |

## License

MIT — see [LICENSE](LICENSE).
