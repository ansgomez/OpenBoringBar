import CoreGraphics

enum BarDisplayVisibility: String, CaseIterable {
    case everyDisplay
    case mainDisplayOnly

    var menuTitle: String {
        switch self {
        case .everyDisplay:
            return "Every Display"
        case .mainDisplayOnly:
            return "Main Display Only"
        }
    }

    func includes(displayID: CGDirectDisplayID, mainDisplayID: CGDirectDisplayID?) -> Bool {
        switch self {
        case .everyDisplay:
            return true
        case .mainDisplayOnly:
            return displayID == mainDisplayID
        }
    }

    func hiddenDisplayIDs(
        _ displayIDs: [CGDirectDisplayID],
        mainDisplayID: CGDirectDisplayID?
    ) -> Set<CGDirectDisplayID> {
        Set(displayIDs.filter { !includes(displayID: $0, mainDisplayID: mainDisplayID) })
    }
}
