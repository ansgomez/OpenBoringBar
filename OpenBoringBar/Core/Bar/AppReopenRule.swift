/// Decides whether a pill click must also send the app a reopen request (what
/// a Dock click sends), after unhiding, un-minimizing and activating it.
///
/// Many apps (calendars, mail, chat) keep running after their last window is
/// closed. Activating such an app makes it frontmost with nothing to show;
/// only a reopen makes it bring its main window back.
enum AppReopenRule {
    static func shouldReopen(isActive: Bool, hasVisibleWindow: Bool, restoredMinimizedWindow: Bool) -> Bool {
        !isActive || (!hasVisibleWindow && !restoredMinimizedWindow)
    }
}
