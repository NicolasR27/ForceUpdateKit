import SwiftUI

/// Customizes the look of the built-in update UI.
///
/// Every field has a sensible default — override only what you want:
///
/// ```swift
/// ContentView()
///     .checkForUpdates(
///         configURL: configURL,
///         appearance: UpdateAppearance(
///             image: Image("update-hero"),   // your own illustration
///             tint: .orange,
///             title: "Time to refresh!",
///             updateButtonTitle: "Get the update"
///         )
///     )
/// ```
///
/// For complete control, skip the modifier and build your own UI around
/// ``UpdateManager`` — ``ForceUpdateView`` and ``SoftUpdateBannerView`` are
/// public and optional.
public struct UpdateAppearance {
    /// Custom hero image for the blocking screen. When nil, a mesh-gradient
    /// glow with the system update symbol is shown.
    public var image: Image?

    /// Accent color applied to the update UI. When nil, inherits the app's tint.
    public var tint: Color?

    /// Title on the blocking screen. Default: "Update Required".
    public var title: String

    /// Title on the soft-update banner. Default: "Update Available".
    public var bannerTitle: String

    /// Label of the button that opens the App Store. Default: "Update Now"
    /// on the blocking screen; the banner always uses the shorter "Update".
    public var updateButtonTitle: String

    /// Label of the banner's dismiss button. Default: "Later".
    public var laterButtonTitle: String

    public init(
        image: Image? = nil,
        tint: Color? = nil,
        title: String = "Update Required",
        bannerTitle: String = "Update Available",
        updateButtonTitle: String = "Update Now",
        laterButtonTitle: String = "Later"
    ) {
        self.image = image
        self.tint = tint
        self.title = title
        self.bannerTitle = bannerTitle
        self.updateButtonTitle = updateButtonTitle
        self.laterButtonTitle = laterButtonTitle
    }
}
