import SwiftUI
import UIKit

enum AppTheme {
    static let accent = Color(red: 0.34, green: 0.28, blue: 0.72)
    static let ink = Color(red: 0.11, green: 0.10, blue: 0.18)

    /// Versão mais clara do acento para textos pequenos sobre fundo escuro (modo escuro).
    static let accentText = Color(UIColor { $0.userInterfaceStyle == .dark ? UIColor(red: 0.62, green: 0.56, blue: 0.95, alpha: 1) : UIColor(red: 0.34, green: 0.28, blue: 0.72, alpha: 1) })

    /// Gradiente vertical dos retratos; mesmas cores gravadas em Scripts/prepare_artwork.py.
    static let portraitGradient = LinearGradient(
        colors: [Color(red: 28 / 255, green: 26 / 255, blue: 46 / 255),
                 Color(red: 87 / 255, green: 71 / 255, blue: 184 / 255)],
        startPoint: .top,
        endPoint: .bottom
    )

    enum Radius {
        static let small: CGFloat = 10
        static let medium: CGFloat = 14
        static let large: CGFloat = 18
        static let xl: CGFloat = 26
    }

    enum Spacing {
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 24
    }

    /// Sombra suave de cards claros. Desligada no modo escuro, onde o contraste já separa os blocos.
    struct CardShadow: ViewModifier {
        @Environment(\.colorScheme) private var colorScheme

        func body(content: Content) -> some View {
            content.shadow(
                color: colorScheme == .dark ? Color.clear : Color.black.opacity(0.08),
                radius: 12,
                x: 0,
                y: 4
            )
        }
    }

    /// Fonte serifada que escala com Dynamic Type. A faixa de tamanho escolhe o text style base.
    static func display(_ size: CGFloat, weight: Font.Weight = .bold) -> Font {
        let style: Font.TextStyle
        if size >= 26 {
            style = .title
        } else if size >= 20 {
            style = .title2
        } else if size >= 18 {
            style = .title3
        } else {
            // Títulos de 16 pt (cards de coleção, com lineLimit(1)): .title3 seria 20 pt e cortaria o texto.
            style = .callout
        }
        return Font.system(style, design: .serif).weight(weight)
    }
}

extension View {
    /// Aplica a sombra suave de card (ver AppTheme.CardShadow). Use depois de clipShape/background.
    func appCardShadow() -> some View {
        modifier(AppTheme.CardShadow())
    }
}

/// Estilo de botão para cards: reduz levemente a escala ao pressionar. Sem escala com "Reduzir movimento".
struct PressableCardStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect((configuration.isPressed && !reduceMotion) ? 0.97 : 1)
            .animation(reduceMotion ? nil : Animation.snappy, value: configuration.isPressed)
    }
}

struct MusicCategory: Identifiable {
    let key: String
    let title: String
    let subtitle: String
    let symbol: String
    let colors: [Color]

    var id: String { key }

    var artworkAsset: String? {
        switch key {
        case "foco_profundo": "FocusArtwork"
        case "piano_dormir": "PianoEveningArtwork"
        case "piano_estudar": "ChopinMidnightArtwork"
        case "classica_leitura": "MozartMorningArtwork"
        default: nil
        }
    }

    var decorationAssets: [String] { ArtworkCatalog.categoryOrnaments[key] ?? [] }

    static let focoProfundo = MusicCategory(
        key: "foco_profundo", title: "Foco Profundo", subtitle: "Concentração sem distrações",
        symbol: "scope",
        colors: [Color(red: 0.16, green: 0.15, blue: 0.42), Color(red: 0.42, green: 0.18, blue: 0.62)])
    static let pianoDormir = MusicCategory(
        key: "piano_dormir", title: "Piano para Dormir", subtitle: "Suavidade para a noite",
        symbol: "moon.stars.fill",
        colors: [Color(red: 0.07, green: 0.10, blue: 0.28), Color(red: 0.20, green: 0.18, blue: 0.48)])
    static let pianoEstudar = MusicCategory(
        key: "piano_estudar", title: "Piano para Estudar", subtitle: "Teclas que acompanham a leitura",
        symbol: "pianokeys",
        colors: [Color(red: 0.04, green: 0.24, blue: 0.28), Color(red: 0.05, green: 0.42, blue: 0.36)])
    static let classicaLeitura = MusicCategory(
        key: "classica_leitura", title: "Clássica para Leitura", subtitle: "Orquestras e câmaras",
        symbol: "book.fill",
        colors: [Color(red: 0.32, green: 0.16, blue: 0.34), Color(red: 0.48, green: 0.20, blue: 0.30)])
    static let barroco = MusicCategory(
        key: "barroco", title: "Barroco", subtitle: "Bach, Vivaldi e contraponto",
        symbol: "building.columns.fill",
        colors: [Color(red: 0.38, green: 0.26, blue: 0.07), Color(red: 0.52, green: 0.34, blue: 0.12)])
    static let brasil = MusicCategory(
        key: "brasil", title: "Música Brasileira", subtitle: "Choros e clássicos do Brasil",
        symbol: "flag.fill",
        colors: [Color(red: 0.05, green: 0.34, blue: 0.22), Color(red: 0.10, green: 0.46, blue: 0.20)])

    static let all: [MusicCategory] = [focoProfundo, pianoDormir, pianoEstudar, classicaLeitura, barroco, brasil]

    static func forKey(_ key: String) -> MusicCategory {
        all.first { $0.key == key } ?? focoProfundo
    }
}

struct CategoryArtwork: View {
    let category: MusicCategory

    var body: some View {
        ZStack {
            if let artworkAsset = category.artworkAsset {
                Image(artworkAsset)
                    .resizable()
                    .scaledToFill()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .clipped()
                LinearGradient(colors: [.clear, .black.opacity(0.18)], startPoint: .center, endPoint: .bottom)
            } else {
                LinearGradient(colors: category.colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                Image(systemName: category.symbol)
                    .font(.system(size: 90, weight: .ultraLight))
                    .foregroundStyle(.white.opacity(0.22))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(18)
            }

            ForEach(category.decorationAssets.indices, id: \.self) { index in
                Image(category.decorationAssets[index])
                    .resizable()
                    .scaledToFit()
                    .frame(width: index == 0 ? 76 : 54, height: index == 0 ? 76 : 54)
                    .opacity(category.artworkAsset == nil ? 0.18 : 0.11)
                    .frame(
                        maxWidth: .infinity,
                        maxHeight: .infinity,
                        alignment: index.isMultiple(of: 2) ? .topTrailing : .bottomTrailing
                    )
                    .padding(10)
                    .accessibilityHidden(true)
            }
        }
        .clipped()
        .accessibilityHidden(true)
    }
}

struct TrackArtwork: View {
    let track: Track

    var body: some View {
        Group {
            if let portrait = ArtworkCatalog.portrait(for: track.composer) {
                ZStack {
                    // Mesmo gradiente vertical gravado no retrato (ver Scripts/prepare_artwork.py),
                    // para que as laterais de cards retangulares não mostrem uma faixa de cor diferente.
                    AppTheme.portraitGradient
                    Image(portrait)
                        .resizable()
                        .scaledToFit()
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                }
                .clipped()
                .accessibilityHidden(true)
            } else {
                CategoryArtwork(category: track.category)
            }
        }
    }
}

struct TrackRow: View {
    let track: Track
    var isCurrent: Bool = false
    var isPlaying: Bool = false
    let onPlay: () -> Void

    var body: some View {
        HStack(spacing: 14) {
            TrackArtwork(track: track)
                .frame(width: 56, height: 56)
                .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.small, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(track.work)
                    .font(.headline)
                    .foregroundStyle(isCurrent ? AppTheme.accentText : Color.primary)
                    .lineLimit(2)
                Text(track.composer).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
                Text(track.category.title)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(AppTheme.accentText)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(track.accessibilitySummary(isCurrent: isCurrent, isPlaying: isPlaying))
            HStack(spacing: 4) {
                if isCurrent && isPlaying {
                    Image(systemName: "waveform")
                        .font(.caption)
                        .foregroundStyle(AppTheme.accentText)
                }
                Text(track.durationText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            .fixedSize()
            .accessibilityHidden(true)
            Button(action: onPlay) {
                Image(systemName: isCurrent && isPlaying ? "pause.fill" : "play.fill")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 44, height: 44)
                    .background(AppTheme.accent, in: Circle())
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isCurrent && isPlaying ? "Pausar \(track.work)" : "Tocar \(track.work)")
            .accessibilityIdentifier("row.play.\(track.id)")
        }
        .padding(AppTheme.Spacing.m)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: AppTheme.Radius.large, style: .continuous))
        .appCardShadow()
    }
}

struct TrackCard: View {
    let track: Track
    var isCurrent: Bool = false
    var isPlaying: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TrackArtwork(track: track)
                .frame(height: 120)
                .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.large, style: .continuous))
                .overlay(alignment: .bottomTrailing) {
                    Image(systemName: isCurrent && isPlaying ? "pause.fill" : "play.fill")
                        .font(.footnote.weight(.bold))
                        .foregroundStyle(.white)
                        .padding(11)
                        .background(.black.opacity(0.32), in: Circle())
                        .padding(10)
                        .accessibilityHidden(true)
                }
            Text(track.work)
                .font(.headline)
                .foregroundStyle(isCurrent ? AppTheme.accentText : Color.primary)
                .lineLimit(2)
                .multilineTextAlignment(.leading)
            Text(track.composer).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            HStack {
                Text(track.category.title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(AppTheme.accentText)
                    .lineLimit(1)
                Spacer()
                if isCurrent && isPlaying {
                    Image(systemName: "waveform")
                        .font(.caption)
                        .foregroundStyle(AppTheme.accentText)
                        .accessibilityHidden(true)
                }
                Text(track.durationText).font(.caption).foregroundStyle(.secondary).monospacedDigit()
            }
        }
    }
}

/// Linha de faixa que também observa PlaybackService, para atualizar pausa/tocando sem depender de AppModel.
struct NowPlayingTrackRow: View {
    let track: Track
    let isCurrent: Bool
    let model: AppModel
    @ObservedObject var playback: PlaybackService
    var context: [Track]? = nil

    var body: some View {
        TrackRow(track: track, isCurrent: isCurrent, isPlaying: isCurrent && playback.isPlaying) {
            TrackActivation.activate(track, isCurrent: isCurrent, model: model, context: context)
        }
    }
}

/// Card da grade inteiro clicável, com o mesmo comportamento de reprodução da linha.
struct NowPlayingTrackCard: View {
    let track: Track
    let isCurrent: Bool
    let model: AppModel
    @ObservedObject var playback: PlaybackService
    var context: [Track]? = nil

    var body: some View {
        Button {
            TrackActivation.activate(track, isCurrent: isCurrent, model: model, context: context)
        } label: {
            TrackCard(track: track, isCurrent: isCurrent, isPlaying: isCurrent && playback.isPlaying)
        }
        .buttonStyle(PressableCardStyle())
        .accessibilityLabel(track.accessibilitySummary(isCurrent: isCurrent, isPlaying: isCurrent && playback.isPlaying))
        .accessibilityIdentifier("track.\(track.id)")
    }
}

/// Ação de tocar de linhas e cards. openPlayer reinicia a faixa, então a faixa atual não passa por ele:
/// tocando pausa; pausada retoma e abre o player.
@MainActor
enum TrackActivation {
    static func activate(_ track: Track, isCurrent: Bool, model: AppModel, context: [Track]? = nil) {
        guard isCurrent else {
            if let context {
                model.openPlayer(for: track, in: context)
            } else {
                model.openPlayer(for: track)
            }
            return
        }
        if model.playback.isPlaying {
            model.playback.pause()
        } else {
            model.playback.resume()
            model.showPlayer = true
        }
    }
}

extension Track {
    /// Licença em português para a interface; valores desconhecidos são mostrados como estão.
    var licenseDisplay: String? {
        guard let license, !license.isEmpty else { return nil }
        switch license.lowercased() {
        case "public domain": return "Domínio público"
        case "cc0": return "CC0 (domínio público)"
        default: return license
        }
    }


    /// Rótulo único para VoiceOver: obra, compositor, categoria, duração e estado de reprodução.
    func accessibilitySummary(isCurrent: Bool, isPlaying: Bool) -> String {
        var parts = [work, composer, category.title]
        if durationText != "--:--" {
            parts.append(durationText)
        }
        if isCurrent {
            parts.append(isPlaying ? "Tocando agora" : "Faixa atual, em pausa")
        }
        return parts.joined(separator: ", ")
    }
}

struct EmptyCatalogView: View {
    let loadFailed: Bool

    var body: some View {
        if loadFailed {
            ContentUnavailableView("Catálogo indisponível", systemImage: "exclamationmark.triangle", description: Text("Não foi possível abrir o catálogo incluído no aplicativo."))
        } else {
            ContentUnavailableView("Nenhuma faixa licenciada", systemImage: "music.note.list", description: Text("As gravações encontradas ainda aguardam comprovação de licença para distribuição. Por isso, elas não podem ser ouvidas neste aplicativo."))
        }
    }
}
