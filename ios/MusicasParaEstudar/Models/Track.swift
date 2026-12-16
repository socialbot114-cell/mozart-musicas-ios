import Foundation

struct Catalog: Decodable {
    let schemaVersion: Int
    let product: Product
    let tracks: [Track]
    let candidates: [Track]
}

struct Product: Decodable {
    let appStoreId: String
    let bundleId: String
}

struct Track: Identifiable, Decodable, Hashable {
    let id: String
    let composer: String
    let work: String
    let durationSeconds: Double?
    let recording: String
    let rightsStatus: String
    let audioPath: String?
    let sourceUrl: URL?
    let sha256: String?
    let license: String?
    let blockedReason: String?

    var categoryKey: String {
        let parts = (audioPath ?? "").split(separator: "/")
        return parts.count > 1 ? String(parts[1]) : ""
    }

    var category: MusicCategory { MusicCategory.forKey(categoryKey) }

    var durationText: String {
        guard let durationSeconds, durationSeconds > 0 else { return "--:--" }
        return Self.format(durationSeconds)
    }

    /// Formata segundos como m:ss. Tempo zero é "0:00" (início da faixa);
    /// "--:--" fica reservado para valores inválidos ou desconhecidos.
    static func format(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds >= 0 else { return "--:--" }
        let total = Int(seconds.rounded(.down))
        return String(format: "%d:%02d", total / 60, total % 60)
    }
}
