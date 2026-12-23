import SwiftUI
import UIKit

struct HomeView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                if model.approvedTracks.isEmpty {
                    EmptyCatalogView(loadFailed: model.catalogLoadFailed)
                        .padding(.top, 120)
                } else {
                    header
                    hero
                    collectionsSection
                    if let current = model.selectedTrack {
                        continueListening(current)
                    }
                    allMusicSection
                }
            }
            .padding(.bottom, 32)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }

    /// Saudação conforme o horário local (5h–11h, 12h–17h; o restante é noite).
    private var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12:
            return "Bom dia"
        case 12..<18:
            return "Boa tarde"
        default:
            return "Boa noite"
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: AppTheme.Spacing.m) {
            VStack(alignment: .leading, spacing: AppTheme.Spacing.xs) {
                Text(greeting)
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AppTheme.accentText)
                Text("Músicas para Estudar")
                    .font(AppTheme.display(27, weight: .bold))
                    .foregroundStyle(.primary)
                Text("Curadoria clássica para foco e descanso")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Image(systemName: "music.note.list")
                .font(.title3.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 48, height: 48)
                .background(AppTheme.accent, in: RoundedRectangle(cornerRadius: AppTheme.Radius.medium, style: .continuous))
                .accessibilityHidden(true)
        }
        .padding(.horizontal)
        .padding(.top, 12)
    }

    /// Categoria do destaque conforme o horário. Se ela estiver vazia, usa a primeira com faixas.
    private var heroCategory: MusicCategory? {
        let hour = Calendar.current.component(.hour, from: Date())
        let preferred: MusicCategory
        switch hour {
        case 5...11:
            preferred = .classicaLeitura
        case 12...17:
            preferred = .pianoEstudar
        case 18...21:
            preferred = .focoProfundo
        default:
            preferred = .pianoDormir
        }
        if !model.tracks(in: preferred).isEmpty {
            return preferred
        }
        return model.categories.first
    }

    private var hero: some View {
        Group {
            if let category = heroCategory, let first = model.tracks(in: category).first {
                Button {
                    model.openPlayer(for: first, in: model.tracks(in: category))
                } label: {
                    ZStack(alignment: .bottomLeading) {
                        CategoryArtwork(category: category)
                        LinearGradient(colors: [.clear, .black.opacity(0.62)], startPoint: UnitPoint(x: 0.5, y: 0.3), endPoint: .bottom)
                        VStack(alignment: .leading, spacing: 6) {
                            Text("Em destaque").font(.caption.weight(.bold)).foregroundStyle(.white.opacity(0.85)).textCase(.uppercase)
                            Text(category.title).font(AppTheme.display(26, weight: .bold)).foregroundStyle(.white)
                            Text(category.subtitle).font(.subheadline).foregroundStyle(.white.opacity(0.85))
                            Label("Tocar · \(first.work)", systemImage: "play.fill")
                                .font(.footnote.weight(.semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 16).padding(.vertical, 9)
                                .background(.white.opacity(0.2), in: Capsule())
                        }
                        .padding(22)
                    }
                    .frame(height: 240)
                    .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.xl, style: .continuous))
                }
                .buttonStyle(PressableCardStyle())
                .accessibilityIdentifier("hero.play")
            }
        }
        .padding(.horizontal)
    }

    private var collectionsSection: some View {
        VStack(alignment: .leading, spacing: AppTheme.Spacing.l) {
            sectionTitle("Coleções em destaque")
            // Folga vertical dentro do scroll para a sombra dos cards não ser cortada; a margem negativa
            // devolve o espaçamento original ao layout.
            ScrollView(.horizontal) {
                HStack(spacing: AppTheme.Spacing.m) {
                    ForEach(ArtworkCatalog.collections) { collection in
                        NavigationLink {
                            ExploreView(
                                model: model,
                                initialCategoryKey: collection.categoryKey,
                                initialComposer: collection.composerSearchTerm
                            )
                        } label: {
                            ZStack(alignment: .bottomLeading) {
                                Image(collection.assetName)
                                    .resizable()
                                    .scaledToFill()
                                    .frame(width: 178, height: 154)
                                    .clipped()
                                LinearGradient(
                                    colors: [.clear, .black.opacity(0.78)],
                                    startPoint: .center,
                                    endPoint: .bottom
                                )
                                Image(collection.ornamentAsset)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 34, height: 34)
                                    .opacity(0.55)
                                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                                    .padding(10)
                                    .accessibilityHidden(true)
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(collection.title)
                                        .font(AppTheme.display(16, weight: .bold))
                                        .foregroundStyle(.white)
                                        .lineLimit(1)
                                    Text(collection.subtitle)
                                        .font(.caption)
                                        .foregroundStyle(.white.opacity(0.82))
                                        .lineLimit(1)
                                }
                                .padding(12)
                            }
                            .frame(width: 178, height: 154)
                            .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.large, style: .continuous))
                            .overlay {
                                RoundedRectangle(cornerRadius: AppTheme.Radius.large, style: .continuous)
                                    .strokeBorder(.primary.opacity(0.06))
                            }
                            .appCardShadow()
                        }
                        .buttonStyle(PressableCardStyle())
                        .accessibilityIdentifier("collection.\(collection.id)")
                    }
                }
                .padding(.horizontal)
                .padding(.vertical, AppTheme.Spacing.l)
            }
            .scrollIndicators(.hidden)
            .padding(.vertical, -AppTheme.Spacing.l)
        }
    }

    private func continueListening(_ track: Track) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Continuar ouvindo")
            NowPlayingTrackRow(track: track, isCurrent: true, model: model, playback: model.playback)
                .padding(.horizontal)
        }
    }

    private var allMusicSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .firstTextBaseline) {
                HStack(spacing: AppTheme.Spacing.s) {
                    sectionAccent
                    Text("Todos os clássicos")
                        .font(AppTheme.display(20, weight: .semibold))
                        .foregroundStyle(.primary)
                }
                Spacer()
                NavigationLink {
                    ExploreView(model: model)
                } label: {
                    Text("Ver tudo")
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(AppTheme.accentText)
                }
                .accessibilityIdentifier("home.seeAll")
            }
            .padding(.horizontal)
            LazyVStack(spacing: 10) {
                ForEach(Array(model.approvedTracks.prefix(8))) { track in
                    NowPlayingTrackRow(
                        track: track,
                        isCurrent: model.selectedTrack?.id == track.id,
                        model: model,
                        playback: model.playback
                    )
                }
            }
            .padding(.horizontal)
        }
    }

    /// Traço decorativo que antecede os títulos de seção.
    private var sectionAccent: some View {
        Capsule()
            .fill(AppTheme.accent)
            .frame(width: 24, height: 3)
            .accessibilityHidden(true)
    }

    private func sectionTitle(_ text: String) -> some View {
        HStack(spacing: AppTheme.Spacing.s) {
            sectionAccent
            Text(text)
                .font(AppTheme.display(20, weight: .semibold))
                .foregroundStyle(.primary)
        }
        .padding(.horizontal)
    }
}
