import XCTest
@testable import MusicasParaEstudar

@MainActor
final class FocusCompletionTests: XCTestCase {
    private var suiteNames: [String] = []

    override func tearDown() {
        for name in suiteNames {
            UserDefaults.standard.removePersistentDomain(forName: name)
        }
        suiteNames.removeAll()
        super.tearDown()
    }

    func testSameSessionEndIsRecordedOnlyOnce() throws {
        let store = FocusStore(defaults: try makeDefaults())
        let endedAt = 1_800_000_000.0

        XCTAssertTrue(store.recordCompletion(minutes: 25, endedAt: endedAt))
        XCTAssertFalse(store.recordCompletion(minutes: 25, endedAt: endedAt))

        XCTAssertEqual(store.sessions, 1)
        XCTAssertEqual(store.completedMinutes, 25)
    }

    func testDuplicateGuardSurvivesReopeningTheStore() throws {
        let defaults = try makeDefaults()
        let endedAt = 1_800_000_000.5

        XCTAssertTrue(FocusStore(defaults: defaults).recordCompletion(minutes: 50, endedAt: endedAt))

        let reopened = FocusStore(defaults: defaults)
        XCTAssertFalse(reopened.recordCompletion(minutes: 50, endedAt: endedAt))
        XCTAssertEqual(reopened.sessions, 1)
        XCTAssertEqual(reopened.completedMinutes, 50)
    }

    func testDifferentSessionEndsAreCountedSeparately() throws {
        let store = FocusStore(defaults: try makeDefaults())

        XCTAssertTrue(store.recordCompletion(minutes: 25, endedAt: 1_800_000_000))
        XCTAssertTrue(store.recordCompletion(minutes: 25, endedAt: 1_800_001_500))

        XCTAssertEqual(store.sessions, 2)
        XCTAssertEqual(store.completedMinutes, 50)
    }

    func testInvalidEndIsIgnored() throws {
        let store = FocusStore(defaults: try makeDefaults())

        XCTAssertFalse(store.recordCompletion(minutes: 25, endedAt: 0))
        XCTAssertEqual(store.sessions, 0)
        XCTAssertEqual(store.completedMinutes, 0)
    }

    func testSummaryUsesSingularAndPluralCorrectly() {
        XCTAssertEqual(FocusFormat.summary(minutes: 0, sessions: 0), "0 minutos estudados · 0 sessões")
        XCTAssertEqual(FocusFormat.summary(minutes: 1, sessions: 1), "1 minuto estudado · 1 sessão")
        XCTAssertEqual(FocusFormat.summary(minutes: 25, sessions: 1), "25 minutos estudados · 1 sessão")
        XCTAssertEqual(FocusFormat.summary(minutes: 50, sessions: 2), "50 minutos estudados · 2 sessões")
    }

    private func makeDefaults() throws -> UserDefaults {
        let name = UUID().uuidString
        suiteNames.append(name)
        return try XCTUnwrap(UserDefaults(suiteName: name))
    }
}
