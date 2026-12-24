import XCTest
@testable import MusicasParaEstudar

/// Verifica o catálogo real empacotado no app (não um fixture): 45 faixas aprovadas, IDs únicos,
/// duração positiva e cada áudio resolvido dentro do mesmo bundle.
final class CatalogIntegrityTests: XCTestCase {
    /// O catálogo e os áudios ficam no bundle do próprio app, o mesmo bundle da classe AppModel.
    private let bundle = Bundle(for: AppModel.self)

    private func loadCatalog() throws -> Catalog {
        try BundleCatalogRepository(bundle: bundle).load()
    }

    func testBundledCatalogHas45ApprovedTracks() throws {
        let catalog = try loadCatalog()
        let approved = catalog.tracks.filter { $0.rightsStatus == "approved" }
        XCTAssertEqual(catalog.tracks.count, 45)
        XCTAssertEqual(approved.count, 45, "Toda faixa empacotada precisa estar aprovada")
    }

    func testTrackIDsAreUnique() throws {
        let ids = try loadCatalog().tracks.map(\.id)
        XCTAssertEqual(Set(ids).count, ids.count, "IDs duplicados no catálogo")
    }

    func testEveryTrackHasPositiveDuration() throws {
        for track in try loadCatalog().tracks {
            let duration = try XCTUnwrap(track.durationSeconds, "Sem durationSeconds: \(track.id)")
            XCTAssertGreaterThan(duration, 0, "Duração inválida: \(track.id)")
        }
    }

    func testEveryAudioPathResolvesInTheSameBundle() throws {
        for track in try loadCatalog().tracks {
            let value = try XCTUnwrap(track.audioPath, "Sem audioPath: \(track.id)")
            let path = try XCTUnwrap(BundleResourcePath(value), "audioPath inválido: \(value)")
            XCTAssertNotNil(path.url(in: bundle), "Áudio ausente no bundle: \(value)")
        }
    }
}
