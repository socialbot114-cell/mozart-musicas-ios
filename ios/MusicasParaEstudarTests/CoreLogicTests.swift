import XCTest
@testable import MusicasParaEstudar

private struct StubCatalogRepository: CatalogRepositoryProtocol {
    let catalog: Catalog

    func load() throws -> Catalog {
        catalog
    }
}

@MainActor
final class CoreLogicTests: XCTestCase {
    private let favoritesKey = "br.com.musicaspara.estudar.favoriteTrackIDs"
    private var suiteNames: [String] = []

    override func setUp() {
        super.setUp()
        UserDefaults.standard.removeObject(forKey: favoritesKey)
    }

    override func tearDown() {
        UserDefaults.standard.removeObject(forKey: favoritesKey)
        for name in suiteNames {
            UserDefaults.standard.removePersistentDomain(forName: name)
        }
        suiteNames.removeAll()
        super.tearDown()
    }

    // MARK: - Track formatting

    func testFormatShowsMinutesAndSeconds() {
        XCTAssertEqual(Track.format(0), "0:00")
        XCTAssertEqual(Track.format(65), "1:05")
        XCTAssertEqual(Track.format(59.9), "0:59")
    }

    func testFormatUsesPlaceholderForNegativeAndNonFiniteValues() {
        XCTAssertEqual(Track.format(-1), "--:--")
        XCTAssertEqual(Track.format(.nan), "--:--")
    }

    func testDurationTextUsesPlaceholderWhenDurationIsMissingOrZero() {
        XCTAssertEqual(makeTrack(id: "sem-duracao", durationSeconds: nil).durationText, "--:--")
        XCTAssertEqual(makeTrack(id: "duracao-zero", durationSeconds: 0).durationText, "--:--")
    }

    func testDurationTextFormatsKnownDuration() {
        XCTAssertEqual(makeTrack(id: "com-duracao", durationSeconds: 125).durationText, "2:05")
    }

    // MARK: - Focus totals

    func testFocusStoreAccumulatesMinutesAndSessions() throws {
        let store = FocusStore(defaults: try makeIsolatedDefaults())
        XCTAssertEqual(store.completedMinutes, 0)
        XCTAssertEqual(store.sessions, 0)

        store.record(minutes: 25)
        store.record(minutes: 50)

        XCTAssertEqual(store.completedMinutes, 75)
        XCTAssertEqual(store.sessions, 2)
    }

    func testFocusStorePersistsTotalsAcrossInstances() throws {
        let defaults = try makeIsolatedDefaults()
        FocusStore(defaults: defaults).record(minutes: 90)

        let reloaded = FocusStore(defaults: defaults)
        XCTAssertEqual(reloaded.completedMinutes, 90)
        XCTAssertEqual(reloaded.sessions, 1)
    }

    // MARK: - AppModel queue and favorites

    func testEnqueueKeepsOrderAndIgnoresDuplicates() {
        let model = makeModel()
        let tracks = fixtureTracks

        model.enqueue(tracks[0])
        model.enqueue(tracks[1])
        model.enqueue(tracks[0])

        XCTAssertEqual(model.queuedTracks.map(\.id), ["faixa-a", "faixa-b"])
        XCTAssertTrue(model.isQueued(tracks[0]))
        XCTAssertFalse(model.isQueued(tracks[2]))
    }

    func testRemoveFromQueueDropsOnlyThatTrack() {
        let model = makeModel()
        let tracks = fixtureTracks

        model.enqueue(tracks[0])
        model.enqueue(tracks[1])
        model.enqueue(tracks[2])
        model.removeFromQueue(tracks[1])

        XCTAssertEqual(model.queuedTracks.map(\.id), ["faixa-a", "faixa-c"])
    }

    func testClearQueueEmptiesTheQueue() {
        let model = makeModel()
        let tracks = fixtureTracks

        model.enqueue(tracks[0])
        model.enqueue(tracks[2])
        model.clearQueue()

        XCTAssertTrue(model.queuedTracks.isEmpty)
        XCTAssertFalse(model.isQueued(tracks[0]))
        XCTAssertFalse(model.isQueued(tracks[2]))
    }

    func testToggleFavoriteUpdatesStateAndStandardDefaults() {
        let model = makeModel()
        let track = fixtureTracks[0]
        XCTAssertFalse(model.isFavorite(track))

        model.toggleFavorite(track)
        XCTAssertTrue(model.isFavorite(track))
        XCTAssertEqual(model.favoriteTracks.map(\.id), [track.id])
        XCTAssertEqual(UserDefaults.standard.stringArray(forKey: favoritesKey), [track.id])

        model.toggleFavorite(track)
        XCTAssertFalse(model.isFavorite(track))
        XCTAssertTrue(model.favoriteTracks.isEmpty)
        XCTAssertEqual(UserDefaults.standard.stringArray(forKey: favoritesKey), [])
    }

    func testFavoritesAreRestoredByANewModel() {
        makeModel().toggleFavorite(fixtureTracks[2])

        let reloaded = makeModel()
        XCTAssertTrue(reloaded.isFavorite(fixtureTracks[2]))
        XCTAssertFalse(reloaded.isFavorite(fixtureTracks[0]))
    }

    // MARK: - Helpers

    private var fixtureTracks: [Track] {
        [
            makeTrack(id: "faixa-a", durationSeconds: 120),
            makeTrack(id: "faixa-b", durationSeconds: 90),
            makeTrack(id: "faixa-c", durationSeconds: 75)
        ]
    }

    private func makeTrack(id: String, durationSeconds: Double? = nil) -> Track {
        Track(id: id, composer: "Compositor de teste", work: "Obra de teste", durationSeconds: durationSeconds, recording: "Gravação de teste", rightsStatus: "approved", audioPath: "Audio/example/\(id).mp3", sourceUrl: nil, sha256: nil, license: nil, blockedReason: nil)
    }

    private func makeModel() -> AppModel {
        let catalog = Catalog(schemaVersion: 1, product: Product(appStoreId: "6813681353", bundleId: "br.com.musicaspara.estudar"), tracks: fixtureTracks, candidates: [])
        return AppModel(repository: StubCatalogRepository(catalog: catalog))
    }

    private func makeIsolatedDefaults() throws -> UserDefaults {
        let name = UUID().uuidString
        suiteNames.append(name)
        return try XCTUnwrap(UserDefaults(suiteName: name))
    }
}
