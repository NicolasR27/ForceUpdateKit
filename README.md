# ForceUpdateKit

Simple force-update UI for SwiftUI apps.

ForceUpdateKit can show:

- A blocking update screen for required updates
- A dismissible banner for optional updates
- App Store lookup checks
- Hosted JSON checks

Requires iOS 26+, macOS 26+, and Swift 6.

## Install

Add this package in Xcode:

```text
https://github.com/NicolasR27/ForceUpdateKit
```

## Usage

```swift
import SwiftUI
import ForceUpdateKit

@main
struct MyApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                .checkForUpdates(options: UpdateOptions())
        }
    }
}
```

This checks the App Store once per day and shows a banner if an update is available.

## Required Updates

For required updates, host a JSON file:

```json
{
    "minimumVersion": "2.0.0",
    "minimumVersionMessage": "Please update to continue.",
    "recommendedVersion": "2.1.0",
    "recommendedVersionMessage": "A new version is available.",
    "storeURL": "https://apps.apple.com/app/id123456789"
}
```

Use it like this:

```swift
ContentView()
    .checkForUpdates(
        options: UpdateOptions(configURL: URL(string: "https://example.com/app-config.json")!)
    )
```

Behavior:

- Below `minimumVersion`: blocking update screen
- Below `recommendedVersion`: dismissible banner
- Otherwise: no UI

Only `minimumVersion` and `minimumVersionMessage` are required.

## Custom UI

```swift
ContentView()
    .checkForUpdates(
        options: UpdateOptions(
            configURL: configURL,
            appearance: UpdateAppearance(
                tint: .orange,
                title: "Update Required",
                updateButtonTitle: "Update Now",
                laterButtonTitle: "Later"
            )
        )
    )
```

## Manual Check

```swift
struct SettingsView: View {
    @Environment(UpdateManager.self) private var updateManager

    var body: some View {
        Button("Check for Updates") {
            Task {
                await updateManager.checkNow()
            }
        }
    }
}
```

## Server-Triggered Updates

When your API refuses an old build (for example `HTTP 426 Upgrade Required`),
own the manager and block from the network layer:

```swift
@MainActor enum AppUpdates {
    static let manager = UpdateManager(checker: AppStoreLookupChecker(), storeURL: storeURL)
}

ContentView()
    .checkForUpdates(manager: AppUpdates.manager)

// Wherever a response comes back:
if http.statusCode == 426 {
    AppUpdates.manager.requireUpdate(message: "This version is no longer supported.")
}
```

The block can't be skipped and holds for the rest of the session; no later
check clears it.

## API

- `checkForUpdates(options:)`
- `checkForUpdates(manager:appearance:)`
- `UpdateOptions`
- `UpdateManager`
- `RemoteJSONVersionChecker`
- `AppStoreLookupChecker`
- `AppVersion`
- `UpdateAppearance`
- `ForceUpdateView`
- `SoftUpdateBannerView`

## License

MIT. See [LICENSE](LICENSE).
