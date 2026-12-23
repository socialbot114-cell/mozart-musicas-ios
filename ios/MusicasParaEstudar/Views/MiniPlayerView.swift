import SwiftUI
import UIKit

struct MiniPlayerView: View {
    @ObservedObject var model: AppModel
    @ObservedObject var playback: PlaybackService
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Group {
            if let track = model.selectedTrack, !model.showPlayer {
                bar(for: track)
                    .transition(miniPlayerTransition)
            }
        }
        .animation(reduceMotion ? nil : Animation.snappy, value: model.selectedTrack?.id)
    }

    /// Com reduzir movimento ligado, a barra só aparece com fade, sem deslizar.
    private var miniPlayerTransition: AnyTransition {
        if reduceMotion {
            return AnyTransition.opacity
        }
        return AnyTransition.move(edge: .bottom).combined(with: AnyTransition.opacity)
    }

    private func bar(for track: Track) -> some View {
        HStack(spacing: 10) {
            Button {
                model.showPlayer = true
            } label: {
                HStack(spacing: 12) {
                    TrackArtwork(track: track)
                        .frame(width: 44, height: 44)
                        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.work).font(.subheadline.weight(.semibold)).foregroundStyle(.primary).lineLimit(1)
                        Text(track.composer).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                    }
                    .contentShape(Rectangle())
                }
            }
            .buttonStyle(.plain)
            .accessibilityHint("Toque duas vezes para abrir o player")
            .accessibilityIdentifier("miniplayer.open")

            Spacer()

            Button {
                playback.toggle()
            } label: {
                Image(systemName: playback.isPlaying ? "pause.fill" : "play.fill")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 40, height: 40)
                    .background(AppTheme.accent, in: Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(playback.isPlaying ? "Pausar" : "Reproduzir")
            .accessibilityIdentifier("miniplayer.toggle")

            Button {
                model.playNextTrack(after: track)
            } label: {
                Image(systemName: "forward.fill")
                    .font(.headline)
                    .foregroundStyle(.primary)
                    .frame(width: 40, height: 40)
                    .background(Color(.secondarySystemFill), in: Circle())
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Próxima faixa")
            .accessibilityIdentifier("miniplayer.next")
        }
        .accessibilityElement(children: .contain)
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .overlay(alignment: .bottom) {
            progressBar
        }
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 18, style: .continuous).strokeBorder(.primary.opacity(0.06)))
        .padding(.horizontal, 12)
        .padding(.bottom, 6)
    }

    /// Fração 0...1 da faixa tocada. Duração zero, desconhecida ou inválida resulta em 0.
    private var progressFraction: Double {
        let total = playback.duration
        let current = playback.currentTime
        guard total.isFinite, total > 0, current.isFinite else { return 0 }
        return min(max(current / total, 0), 1)
    }

    private var progressBar: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(0.12))
                Capsule()
                    .fill(AppTheme.accent)
                    .frame(width: proxy.size.width * progressFraction)
            }
        }
        .frame(height: 3)
        .padding(.horizontal, 14)
        .padding(.bottom, 3)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
