import Combine
import SwiftUI
import UIKit

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var catalog: Catalog
    @Published private(set) var catalogLoadFailed = false
    @Published var selectedTrack: Track?
    @Published var showPlayer = false
    @Published var shuffleEnabled = false
    @Published private(set) var favoriteTrackIDs: Set<String>
    @Published private(set) var queuedTrackIDs: [String] = []
    /// Lista em que o usuário está navegando (categoria ou filtro). Nil quer dizer "todas as aprovadas".
    @Published private(set) var playbackContext: [Track]? = nil
    let playback = PlaybackService()
    private let repository: CatalogRepositoryProtocol
    /// IDs já tocados no embaralhamento atual (até 50).
    private var shuffleHistory: [String] = []
    /// Faixas tocadas antes da atual, para o "anterior" voltar ao que realmente tocou (até 50).
    private var playbackHistory: [Track] = []
    /// Posição (em segundos) do último salvamento, para salvar a cada ~5 s.
    private var lastSavedSeconds: Double = 0
    private var cancellables = Set<AnyCancellable>()

    init(repository: CatalogRepositoryProtocol) {
        self.repository = repository
        favoriteTrackIDs = Set(UserDefaults.standard.stringArray(forKey: Self.favoritesStorageKey) ?? [])
        do {
            catalog = try repository.load()
        } catch {
            catalog = Catalog(
                schemaVersion: 1,
                product: Product(appStoreId: "6813681353", bundleId: "br.com.musicaspara.estudar"),
                tracks: [],
                candidates: []
            )
            catalogLoadFailed = true
        }

        playback.onNextTrackRequested = { [weak self] in
            guard let self, let track = self.playback.currentTrack else { return }
            self.playNextTrack(after: track)
        }
        playback.onPreviousTrackRequested = { [weak self] in
            guard let self, let track = self.playback.currentTrack else { return }
            self.playPreviousTrack(from: track)
        }
        playback.onTrackFinished = { [weak self] in
            guard let self, let track = self.playback.currentTrack else { return }
            self.playNextTrack(after: track)
        }

        // Restaura antes de observar, para que a restauração não sobrescreva a posição salva.
        restorePlaybackState()
        observePlaybackState()
    }

    private func restorePlaybackState() {
        let defaults = UserDefaults.standard
        shuffleEnabled = defaults.bool(forKey: Self.shuffleStorageKey)
        playback.setRepeating(defaults.bool(forKey: Self.repeatStorageKey))
        // A última faixa aparece no mini player já pausada: não toca nem abre o player.
        guard let savedID = defaults.string(forKey: Self.lastTrackStorageKey),
              let track = approvedTracks.first(where: { $0.id == savedID }) else { return }
        selectedTrack = track
        playback.prepare(track, startingAt: defaults.double(forKey: Self.lastPositionStorageKey))
    }

    private func observePlaybackState() {
        $shuffleEnabled
            .sink { value in
                UserDefaults.standard.set(value, forKey: AppModel.shuffleStorageKey)
            }
            .store(in: &cancellables)

        playback.$isRepeating
            .sink { value in
                UserDefaults.standard.set(value, forKey: AppModel.repeatStorageKey)
            }
            .store(in: &cancellables)

        playback.$isPlaying
            .sink { [weak self] isPlaying in
                if !isPlaying { self?.savePlaybackState() }
            }
            .store(in: &cancellables)

        playback.$currentTime
            .sink { [weak self] time in
                guard let self, abs(time - self.lastSavedSeconds) >= 5 else { return }
                self.savePlaybackState(position: time)
            }
            .store(in: &cancellables)

        NotificationCenter.default.publisher(for: UIApplication.didEnterBackgroundNotification)
            .sink { [weak self] _ in self?.savePlaybackState() }
            .store(in: &cancellables)
    }

    /// Salva a faixa atual e a posição. Chamada pelo observador de tempo, ao pausar, ao ir para o fundo e ao trocar de faixa.
    private func savePlaybackState(position: Double? = nil) {
        guard let track = playback.currentTrack else { return }
        let seconds = position ?? playback.currentTime
        let safeSeconds = seconds.isFinite ? max(0, seconds) : 0
        UserDefaults.standard.set(track.id, forKey: Self.lastTrackStorageKey)
        UserDefaults.standard.set(safeSeconds, forKey: Self.lastPositionStorageKey)
        lastSavedSeconds = safeSeconds
    }

    var approvedTracks: [Track] { catalog.tracks.filter { $0.rightsStatus == "approved" } }

    var favoriteTracks: [Track] { approvedTracks.filter { favoriteTrackIDs.contains($0.id) } }

    var queuedTracks: [Track] {
        queuedTrackIDs.compactMap { id in approvedTracks.first { $0.id == id } }
    }

    private static let favoritesStorageKey = "br.com.musicaspara.estudar.favoriteTrackIDs"
    private static let lastTrackStorageKey = "br.com.musicaspara.estudar.lastTrackID"
    private static let lastPositionStorageKey = "br.com.musicaspara.estudar.lastPositionSeconds"
    private static let shuffleStorageKey = "br.com.musicaspara.estudar.shuffleEnabled"
    private static let repeatStorageKey = "br.com.musicaspara.estudar.isRepeating"
    private static let historyLimit = 50

    var categories: [MusicCategory] {
        MusicCategory.all.filter { cat in approvedTracks.contains { $0.categoryKey == cat.key } }
    }

    func tracks(in category: MusicCategory) -> [Track] {
        approvedTracks.filter { $0.categoryKey == category.key }
    }

    /// Seleciona e toca a faixa sem contexto: próxima e anterior passam a usar todas as aprovadas.
    func select(_ track: Track) {
        playbackContext = nil
        startPlayback(track)
    }

    /// Seleciona e toca a faixa dentro de uma lista (categoria ou filtro), que guia próxima e anterior.
    func select(_ track: Track, in context: [Track]) {
        playbackContext = context
        startPlayback(track)
    }

    func openPlayer(for track: Track) {
        select(track)
        showPlayer = true
    }

    func openPlayer(for track: Track, in context: [Track]) {
        select(track, in: context)
        showPlayer = true
    }

    func isFavorite(_ track: Track) -> Bool { favoriteTrackIDs.contains(track.id) }

    func isQueued(_ track: Track) -> Bool { queuedTrackIDs.contains(track.id) }

    func toggleFavorite(_ track: Track) {
        if favoriteTrackIDs.contains(track.id) {
            favoriteTrackIDs.remove(track.id)
        } else {
            favoriteTrackIDs.insert(track.id)
        }
        UserDefaults.standard.set(favoriteTrackIDs.sorted(), forKey: Self.favoritesStorageKey)
    }

    func enqueue(_ track: Track) {
        guard !queuedTrackIDs.contains(track.id) else { return }
        queuedTrackIDs.append(track.id)
    }

    func removeFromQueue(_ track: Track) {
        queuedTrackIDs.removeAll { $0 == track.id }
    }

    func clearQueue() { queuedTrackIDs.removeAll() }

    func playPreviousTrack(from track: Track) {
        // Volta à faixa realmente tocada antes; sem histórico, vai ao vizinho da lista.
        if let previous = playbackHistory.popLast() {
            startPlayback(previous, pushingPrevious: false)
            return
        }
        playAdjacentTrack(to: track, offset: -1)
    }

    func playNextTrack(after track: Track) {
        if let queuedTrack = queuedTracks.first {
            removeFromQueue(queuedTrack)
            startPlayback(queuedTrack)
            return
        }

        if shuffleEnabled, let randomTrack = randomUnplayedTrack(after: track) {
            startPlayback(randomTrack)
            return
        }
        playAdjacentTrack(to: track, offset: 1)
    }

    /// Toca a faixa e guarda a anterior no histórico (exceto quando volta pelo próprio histórico).
    private func startPlayback(_ track: Track, pushingPrevious: Bool = true) {
        if pushingPrevious, let previous = playback.currentTrack, previous.id != track.id {
            playbackHistory.append(previous)
            if playbackHistory.count > Self.historyLimit {
                playbackHistory.removeFirst(playbackHistory.count - Self.historyLimit)
            }
        }
        selectedTrack = track
        playback.play(track)
        rememberShuffled(track)
        savePlaybackState()
    }

    private func rememberShuffled(_ track: Track) {
        shuffleHistory.removeAll { $0 == track.id }
        shuffleHistory.append(track.id)
        if shuffleHistory.count > Self.historyLimit {
            shuffleHistory.removeFirst(shuffleHistory.count - Self.historyLimit)
        }
    }

    /// Lista em que próxima e anterior navegam: o contexto atual, se contiver a faixa; senão, as aprovadas.
    private func navigationTracks(containing track: Track) -> [Track] {
        if let context = playbackContext, context.contains(where: { $0.id == track.id }) {
            return context.filter { $0.rightsStatus == "approved" }
        }
        return approvedTracks
    }

    /// Sorteia uma faixa ainda não tocada no ciclo atual. Quando todas já tocaram, zera o histórico.
    private func randomUnplayedTrack(after track: Track) -> Track? {
        let pool = navigationTracks(containing: track).filter { $0.id != track.id }
        guard !pool.isEmpty else { return nil }
        var candidates = pool.filter { !shuffleHistory.contains($0.id) }
        if candidates.isEmpty {
            shuffleHistory.removeAll()
            candidates = pool
        }
        return candidates.randomElement()
    }

    private func playAdjacentTrack(to track: Track, offset: Int) {
        let tracks = navigationTracks(containing: track)
        guard !tracks.isEmpty else { return }
        let currentIndex = tracks.firstIndex { $0.id == track.id } ?? 0
        let targetIndex = (currentIndex + offset + tracks.count) % tracks.count
        startPlayback(tracks[targetIndex])
    }
}

struct RootView: View {
    @StateObject private var model: AppModel
    @Environment(\.horizontalSizeClass) private var sizeClass

    init(repository: CatalogRepositoryProtocol = BundleCatalogRepository()) {
        _model = StateObject(wrappedValue: AppModel(repository: repository))
    }

    var body: some View {
        Group {
            if sizeClass == .regular {
                AdaptiveSplitView(model: model)
            } else {
                PhoneTabView(model: model)
            }
        }
        .fullScreenCover(isPresented: $model.showPlayer) {
            ImmersivePlayerView(model: model, playback: model.playback)
        }
    }
}

struct PhoneTabView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        TabView {
            NavigationStack { addingMiniPlayer(to: HomeView(model: model)) }
                .tabItem { Label("Início", systemImage: "house.fill") }
            NavigationStack { addingMiniPlayer(to: ExploreView(model: model)) }
                .tabItem { Label("Explorar", systemImage: "square.grid.2x2") }
            NavigationStack { addingMiniPlayer(to: FocusView()) }
                .tabItem { Label("Foco", systemImage: "timer") }
            NavigationStack { addingMiniPlayer(to: LibraryView(model: model)) }
                .tabItem { Label("Biblioteca", systemImage: "books.vertical.fill") }
        }
        .tint(AppTheme.accent)
    }

    private func addingMiniPlayer<Content: View>(to content: Content) -> some View {
        content.safeAreaInset(edge: .bottom, spacing: 0) {
            // MiniPlayerView decide sozinho quando aparece, para poder animar a entrada.
            MiniPlayerView(model: model, playback: model.playback)
        }
    }
}

enum SidebarItem: String, CaseIterable, Identifiable, Hashable {
    case home, explore, focus, library
    var id: String { rawValue }
}

struct AdaptiveSplitView: View {
    @ObservedObject var model: AppModel
    @State private var selectedItem: SidebarItem = .home

    /// A lista trabalha com Optional, mas a seleção guardada é sempre um item: um nil vindo do sistema é ignorado.
    private var sidebarSelection: Binding<SidebarItem?> {
        Binding<SidebarItem?>(
            get: { selectedItem },
            set: { newValue in
                if let newValue = newValue {
                    selectedItem = newValue
                }
            }
        )
    }

    var body: some View {
        NavigationSplitView {
            List(selection: sidebarSelection) {
                Label("Início", systemImage: "house.fill").tag(SidebarItem.home)
                Label("Explorar", systemImage: "square.grid.2x2").tag(SidebarItem.explore)
                Label("Foco", systemImage: "timer").tag(SidebarItem.focus)
                Label("Biblioteca", systemImage: "books.vertical.fill").tag(SidebarItem.library)
            }
            .listStyle(.sidebar)
            .navigationTitle("Músicas para Estudar")
        } detail: {
            // Cada item tem a própria pilha de navegação; trocar de item recria a pilha e volta à raiz.
            NavigationStack {
                detailContent
            }
            .id(selectedItem)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                MiniPlayerView(model: model, playback: model.playback)
            }
        }
    }

    @ViewBuilder
    private var detailContent: some View {
        switch selectedItem {
        case .home:
            HomeView(model: model)
        case .explore:
            ExploreView(model: model)
        case .focus:
            FocusView()
        case .library:
            LibraryView(model: model)
        }
    }
}
