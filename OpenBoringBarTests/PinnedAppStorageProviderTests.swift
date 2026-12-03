import XCTest

final class PinnedAppStorageProviderTests: XCTestCase {
    /// One fixed name, cleared before and after each test: a fresh random name per
    /// run left an empty plist in ~/Library/Preferences every time.
    private let suiteName = "OpenBoringBarTests.PinnedAppStorage"
    private var defaults: UserDefaults!

    override func setUp() {
        super.setUp()
        UserDefaults().removePersistentDomain(forName: suiteName)
        defaults = UserDefaults(suiteName: suiteName)
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        super.tearDown()
    }

    func testNothingSavedLoadsNil() {
        XCTAssertNil(PinnedAppStorageProvider(defaults: defaults).load())
    }

    func testRoundTrip() {
        let snapshot = PinnedAppsSnapshot(
            version: PinnedAppsSnapshot.currentVersion,
            mode: .perDisplay,
            sharedPins: [PinnedAppFixtures.safari],
            perDisplayPins: [PinnedAppFixtures.otherUUID: [PinnedAppFixtures.notes]]
        )
        let storage = PinnedAppStorageProvider(defaults: defaults)
        storage.save(snapshot)
        XCTAssertEqual(storage.load(), snapshot)
    }

    func testUndecodableDataLoadsNil() {
        defaults.set(Data("not json".utf8), forKey: PinnedAppStorageProvider.defaultsKey)
        XCTAssertNil(PinnedAppStorageProvider(defaults: defaults).load())
    }

    func testUnknownVersionLoadsNil() {
        var snapshot = PinnedAppsSnapshot.empty
        snapshot.version = PinnedAppsSnapshot.currentVersion + 1
        defaults.set(try? JSONEncoder().encode(snapshot), forKey: PinnedAppStorageProvider.defaultsKey)
        XCTAssertNil(PinnedAppStorageProvider(defaults: defaults).load())
    }
}
