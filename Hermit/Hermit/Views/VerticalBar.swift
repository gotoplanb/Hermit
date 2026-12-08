import SwiftUI

// The folded iPhone Duo's side strip is a "vertical bar" (iOS 27.1): toolbar items
// that prefer it move there, beside the status icons, and fall back to the top bar
// on devices without one (the unfolded Duo, other iPhones).

extension ToolbarContent {
    /// Place this item in the vertical bar when the device has one (iOS 27.1+).
    /// Use icon buttons: the strip's round buttons are too narrow for text titles.
    @ToolbarContentBuilder
    func preferringVerticalBar() -> some ToolbarContent {
        if #available(iOS 27.1, *) {
            axisBehavior(.verticalPreferred)
        } else {
            self
        }
    }
}

extension View {
    /// Keep the navigation bar from minimizing as content scrolls (iOS 27+).
    @ViewBuilder
    func keepingNavigationBarVisible() -> some View {
        if #available(iOS 27.0, *) {
            toolbarMinimizationBehavior(.never, for: .navigationBar)
        } else {
            self
        }
    }
}
