import SwiftUI
import UIKit

struct ImmersivePlayerView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var playback: PlaybackService
    @Environment(\.dismiss) private var dismiss
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var activeSheet: PlayerSheet?
    @State private var isScrubbing = false
    @State private var scrubValue: Double = 0

    var body: some View {
        Group {
            if let track = model.selectedTrack {
                content(for: track)
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "music.note").font(.largeTitle).foregroundStyle(.secondary)
                    Text("Nenhuma faixa selecionada").font(.headline)
                    Text("Escolha uma obra em Explorar.").font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
        .background(Color(.systemBackground).ignoresSafeArea())
        .sheet(item: $activeSheet) { sheet in
            switch sheet {
            case .queue:
                PlayerQueueSheet(model: model)
            case .trackDetails(let track):
                TrackDetailsSheet(track: track)
            }
        }
    }

    private func content(for track: Track) -> some View {
        GeometryReader { proxy in
            ScrollView {
                playerStack(for: track, size: proxy.size)
            }
        }
    }

    private func playerStack(for track: Track, size: CGSize) -> some View {
        let side = artworkSide(for: size)
        return VStack(spacing: 0) {
            topBar(for: track)

            Spacer()

            if sizeClass == .regular {
                // iPad: arte à esquerda; informações e controles à direita.
                HStack(alignment: .center, spacing: 48) {
                    artwork(for: track, side: side)
                    VStack(spacing: 0) {
                        titleBlock(for: track)
                        progressBlock(for: track)
                        controlRows(for: track)
                    }
                    .frame(maxWidth: 440)
                }
                .padding(.horizontal, 32)
            } else {
                artwork(for: track, side: side)
                titleBlock(for: track)
                progressBlock(for: track)
                controlRows(for: track)
            }

            Spacer()
        }
        .padding(.bottom, 20)
        .frame(minHeight: size.height)
    }

    private func topBar(for track: Track) -> some View {
        HStack {
            Button {
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .padding(12)
                    .background(.ultraThinMaterial, in: Circle())
            }
            .accessibilityLabel("Fechar player")
            .accessibilityIdentifier("player.dismiss")
            Spacer()
            Text("Tocando agora").font(.footnote.weight(.medium)).foregroundStyle(.secondary)
            Spacer()
            Button {
                PlayerHaptics.impact()
                model.toggleFavorite(track)
            } label: {
                PlayerControlArtwork(assetName: "PlayerFavorite", selected: model.isFavorite(track), size: 30)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(model.isFavorite(track) ? "Remover dos favoritos" : "Adicionar aos favoritos")
            .accessibilityValue(model.isFavorite(track) ? "Favorito" : "")
            .accessibilityIdentifier("player.favorite")
        }
        .padding(.horizontal)
        .contentShape(Rectangle())
        .simultaneousGesture(dismissGesture)
    }

    private func artwork(for track: Track, side: CGFloat) -> some View {
        TrackArtwork(track: track)
            .frame(width: side, height: side)
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .shadow(color: AppTheme.accent.opacity(0.35), radius: 34, y: 20)
            .contentShape(Rectangle())
            .simultaneousGesture(dismissGesture)
    }

    private func titleBlock(for track: Track) -> some View {
        VStack(spacing: 6) {
            Text(track.work)
                .font(AppTheme.display(24, weight: .bold))
                .foregroundStyle(.primary)
                .multilineTextAlignment(.center)
                .lineLimit(3)
            Text(track.composer).font(.subheadline).foregroundStyle(.secondary)
            Text(track.category.title).font(.caption.weight(.semibold)).foregroundStyle(AppTheme.accent)
        }
        .padding(.horizontal, 28)
        .padding(.top, 28)
    }

    private func progressBlock(for track: Track) -> some View {
        VStack(spacing: 6) {
            Slider(
                value: progressBinding,
                in: 0...max(displayDuration(for: track), 1),
                onEditingChanged: { editing in
                    if editing {
                        scrubValue = playback.currentTime
                        isScrubbing = true
                    } else {
                        playback.seek(to: scrubValue)
                        isScrubbing = false
                        PlayerHaptics.selection()
                    }
                }
            )
            .tint(AppTheme.accent)
            .accessibilityLabel("Progresso da faixa")
            .accessibilityValue(Text(progressAccessibilityValue(for: track)))
            HStack {
                Text(Self.format(displayedTime)).monospacedDigit()
                Spacer()
                Text(track.durationText).monospacedDigit()
            }
            .font(.caption).foregroundStyle(.secondary)
        }
        .padding(.horizontal, 32)
        .padding(.top, 28)
    }

    private func controlRows(for track: Track) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 8) {
                playerButton(assetName: "PlayerShuffle", title: "Aleatório", identifier: "player.shuffle", selected: model.shuffleEnabled) {
                    PlayerHaptics.impact()
                    model.shuffleEnabled.toggle()
                }
                playerButton(assetName: "PlayerPrevious", title: "Faixa anterior", identifier: "player.previous") {
                    PlayerHaptics.impact()
                    model.playPreviousTrack(from: track)
                }
                Button {
                    PlayerHaptics.impact()
                    playback.toggle()
                } label: {
                    Image(playback.isPlaying ? "PlayerPause" : "PlayerPlay")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 62, height: 62)
                        .frame(width: 76, height: 76)
                        .background(AppTheme.accent, in: Circle())
                        .animation(reduceMotion ? nil : Animation.snappy, value: playback.isPlaying)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(playback.isPlaying ? "Pausar" : "Reproduzir")
                .accessibilityIdentifier("player.toggle")
                playerButton(assetName: "PlayerNext", title: "Próxima faixa", identifier: "player.next") {
                    PlayerHaptics.impact()
                    model.playNextTrack(after: track)
                }
                playerButton(assetName: "PlayerRepeat", title: "Repetir faixa", identifier: "player.repeat", selected: playback.isRepeating) {
                    PlayerHaptics.impact()
                    playback.toggleRepeat()
                }
            }
            .padding(.top, 24)

            HStack(spacing: 24) {
                playerButton(
                    assetName: "PlayerVolume",
                    title: playback.isMuted ? "Ativar volume" : "Silenciar",
                    identifier: "player.volume",
                    selected: playback.isMuted
                ) {
                    playback.toggleMute()
                }
                playerButton(
                    assetName: "PlayerAdd",
                    title: model.isQueued(track) ? "Remover da fila" : "Adicionar à fila",
                    identifier: "player.queue.add",
                    selected: model.isQueued(track)
                ) {
                    if model.isQueued(track) { model.removeFromQueue(track) }
                    else { model.enqueue(track) }
                }
                Menu {
                    Button {
                        activeSheet = .queue
                    } label: {
                        Label("Fila (\(model.queuedTracks.count))", systemImage: "text.line.first.and.arrowtriangle.forward")
                    }
                    Button {
                        activeSheet = .trackDetails(track)
                    } label: {
                        Label("Informações e créditos", systemImage: "info.circle")
                    }
                } label: {
                    PlayerControlArtwork(assetName: "PlayerMore", selected: false)
                }
                .accessibilityLabel("Mais opções")
                .accessibilityIdentifier("player.more")
            }
            .padding(.top, 12)
        }
    }

    /// Enquanto o usuário arrasta, mostra o valor do slider; ao soltar, o seek acontece em onEditingChanged(false).
    /// Fora de um arrasto (por exemplo, ajuste pelo VoiceOver), o valor vai direto para o seek.
    private var progressBinding: Binding<Double> {
        Binding(
            get: { displayedTime },
            set: { newValue in
                scrubValue = newValue
                if !isScrubbing {
                    playback.seek(to: newValue)
                }
            }
        )
    }

    private var displayedTime: Double {
        isScrubbing ? scrubValue : playback.currentTime
    }

    private var dismissGesture: some Gesture {
        DragGesture()
            .onEnded { value in
                if value.translation.height > 120 {
                    dismiss()
                }
            }
    }

    /// Iguais ao layout de iPhone quando a largura é compacta. No iPad (largura regular), a arte ocupa a coluna da esquerda.
    private func artworkSide(for size: CGSize) -> CGFloat {
        if sizeClass == .regular {
            return min(560, max(200, min(size.height - 240, size.width * 0.42)))
        }
        return min(300, max(120, size.height - 420))
    }

    private func displayDuration(for track: Track) -> Double {
        if playback.duration > 0 { return playback.duration }
        return track.durationSeconds ?? 0
    }

    private func progressAccessibilityValue(for track: Track) -> String {
        let current = Self.spokenDuration(displayedTime)
        let total = displayDuration(for: track)
        guard total.isFinite, total > 0 else { return current }
        return "\(current) de \(Self.spokenDuration(total))"
    }

    private static func format(_ seconds: Double) -> String {
        Track.format(seconds)
    }

    private static func spokenDuration(_ seconds: Double) -> String {
        guard seconds.isFinite, seconds > 0 else { return "0 segundos" }
        let total = Int(seconds.rounded(.down))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        var parts: [String] = []
        if hours > 0 {
            parts.append(hours == 1 ? "1 hora" : "\(hours) horas")
        }
        if minutes > 0 {
            parts.append(minutes == 1 ? "1 minuto" : "\(minutes) minutos")
        }
        if secs > 0 || parts.isEmpty {
            parts.append(secs == 1 ? "1 segundo" : "\(secs) segundos")
        }
        guard let last = parts.last else { return "0 segundos" }
        if parts.count == 1 { return last }
        return parts.dropLast().joined(separator: ", ") + " e " + last
    }
}

private enum PlayerSheet: Identifiable {
    case queue
    case trackDetails(Track)

    var id: String {
        switch self {
        case .queue: "queue"
        case .trackDetails(let track): "track-\(track.id)"
        }
    }
}

/// Feedback tátil do player. Gera o toque na hora, sem guardar o gerador.
private enum PlayerHaptics {
    static func impact() {
        let generator = UIImpactFeedbackGenerator(style: .light)
        generator.impactOccurred()
    }

    static func selection() {
        let generator = UISelectionFeedbackGenerator()
        generator.selectionChanged()
    }
}

private func playerButton(
    assetName: String,
    title: String,
    identifier: String,
    selected: Bool = false,
    action: @escaping () -> Void
) -> some View {
    Button(action: action) {
        PlayerControlArtwork(assetName: assetName, selected: selected)
    }
    .buttonStyle(.plain)
    .accessibilityLabel(title)
    .accessibilityValue(selected ? "Ativado" : "")
    .accessibilityIdentifier(identifier)
}

private struct PlayerControlArtwork: View {
    let assetName: String
    let selected: Bool
    var size: CGFloat = 30
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Image(assetName)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .frame(width: 48, height: 48)
            .background(
                selected ? AppTheme.accent.opacity(0.16) : Color(.secondarySystemGroupedBackground),
                in: Circle()
            )
            .animation(reduceMotion ? nil : Animation.snappy, value: selected)
            .overlay(Circle().strokeBorder(.primary.opacity(0.05)))
            .contentShape(Circle())
    }
}

private struct PlayerQueueSheet: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Group {
                if model.queuedTracks.isEmpty {
                    ContentUnavailableView("Fila vazia", systemImage: "text.line.first.and.arrowtriangle.forward", description: Text("Adicione uma obra pelo botão + do player."))
                } else {
                    List {
                        ForEach(model.queuedTracks) { track in
                            Button {
                                model.select(track)
                                dismiss()
                            } label: {
                                HStack(spacing: 12) {
                                    TrackArtwork(track: track)
                                        .frame(width: 44, height: 44)
                                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                                    VStack(alignment: .leading) {
                                        Text(track.work).font(.subheadline.weight(.semibold))
                                        Text(track.composer).font(.caption).foregroundStyle(.secondary)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                            .accessibilityIdentifier("queue.track.\(track.id)")
                            .swipeActions {
                                Button(role: .destructive) {
                                    model.removeFromQueue(track)
                                } label: {
                                    Label("Remover", systemImage: "trash")
                                }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Fila")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Concluir") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

private struct TrackDetailsSheet: View {
    let track: Track
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Obra") {
                    LabeledContent("Título", value: track.work)
                    LabeledContent("Compositor", value: track.composer)
                }
                Section("Gravação e direitos") {
                    LabeledContent("Licença", value: track.licenseDisplay ?? "Não informada")
                    LabeledContent("Situação", value: track.rightsStatus == "approved" ? "Aprovada" : "Em revisão")
                    if let source = track.sourceUrl {
                        Link("Abrir fonte da gravação", destination: source)
                    }
                }
            }
            .navigationTitle("Informações da faixa")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Concluir") { dismiss() }
                }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
