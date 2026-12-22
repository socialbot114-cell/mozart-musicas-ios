import StoreKit
import SwiftUI
import UIKit

struct LibraryView: View {
    @ObservedObject var model: AppModel
    @StateObject private var donationStore = DonationStore()

    var body: some View {
        List {
            Section {
                LabeledContent("Obras licenciadas", value: "\(model.approvedTracks.count)")
                LabeledContent("Categorias", value: "\(model.categories.count)")
            } header: {
                Text("Biblioteca")
            } footer: {
                Text("Somente gravações com licença verificada são exibidas.")
            }

            Section("Favoritos") {
                if model.favoriteTracks.isEmpty {
                    Label("Suas obras favoritas aparecerão aqui.", systemImage: "heart")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(model.favoriteTracks) { track in
                        FavoriteTrackRow(
                            track: track,
                            isCurrent: model.selectedTrack?.id == track.id,
                            model: model,
                            playback: model.playback,
                            context: model.favoriteTracks
                        )
                    }
                }
            }

            Section {
                VStack(alignment: .leading, spacing: 12) {
                    Text("Se este app ajuda nos seus momentos de foco, você pode contribuir com o desenvolvimento. A contribuição é opcional, avulsa e não recorrente; o app continua gratuito e sem anúncios.")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)

                    if donationStore.hasContributed {
                        Label("Obrigado por apoiar o desenvolvimento do app!", systemImage: "checkmark.seal.fill")
                            .font(.subheadline.weight(.medium))
                            .accessibilityIdentifier("donation.thankYou")
                    } else if let displayPrice = donationStore.displayPrice {
                        Button {
                            Task { await donationStore.purchase() }
                        } label: {
                            HStack {
                                if donationStore.isPurchasing {
                                    ProgressView()
                                        .tint(.white)
                                }
                                Text(donationStore.isPurchasing ? "Processando…" : "Contribuir")
                                Spacer()
                                Text(displayPrice)
                                    .fontWeight(.semibold)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(AppTheme.accent)
                        .disabled(donationStore.isPurchasing)
                        .accessibilityIdentifier("donation.purchase")
                    } else if donationStore.isLoadingProduct {
                        ProgressView("Carregando contribuição…")
                    } else {
                        Text("A contribuição está indisponível no momento.")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }

                    Button {
                        Task { await donationStore.restorePurchases() }
                    } label: {
                        Label(
                            donationStore.isRestoringPurchase ? "Restaurando…" : "Restaurar compra",
                            systemImage: "arrow.clockwise"
                        )
                    }
                    .buttonStyle(.plain)
                    .font(.footnote)
                    .disabled(donationStore.isRestoringPurchase || donationStore.isPurchasing)
                    .accessibilityIdentifier("donation.restore")

                    if let feedback = donationStore.feedback {
                        Text(feedback)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .accessibilityIdentifier("donation.feedback")
                    }
                }
                .padding(.vertical, 4)
            } header: {
                Text("Apoie o app")
                    .accessibilityIdentifier("donation.section")
            }
            .task {
                await donationStore.loadProduct()
            }

            Section {
                NavigationLink {
                    CreditsView(model: model)
                } label: {
                    Label("Créditos e direitos", systemImage: "checkmark.shield")
                }
                NavigationLink {
                    AboutView()
                } label: {
                    Label("Sobre o app", systemImage: "info.circle")
                }
            }
        }
        .navigationTitle("Biblioteca")
    }
}

struct CreditsView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        List {
            Section {
                Text("Cada gravação publicada possui fonte verificada, licença, território e data de verificação registrados no catálogo incluído no aplicativo.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Label("Composições em domínio público", systemImage: "checkmark.circle")
                Label("Gravações de fonte verificada", systemImage: "checkmark.circle")
            } header: {
                Text("Direitos e fontes")
            }

            Section {
                ForEach(model.approvedTracks) { track in
                    VStack(alignment: .leading, spacing: 3) {
                        Text(track.work)
                            .font(.subheadline.weight(.semibold))
                        Text(track.composer)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        Text(track.license ?? "Licença verificada")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                }
            } header: {
                Text("Faixas e licenças")
            }
        }
        .navigationTitle("Créditos")
        .navigationBarTitleDisplayMode(.inline)
    }
}

/// Favorito com a mesma ação de tocar das outras listas. Destaca a faixa atual e mostra quando ela toca.
private struct FavoriteTrackRow: View {
    let track: Track
    let isCurrent: Bool
    let model: AppModel
    @ObservedObject var playback: PlaybackService
    var context: [Track]? = nil

    var body: some View {
        let isPlaying = isCurrent && playback.isPlaying
        Button {
            TrackActivation.activate(track, isCurrent: isCurrent, model: model, context: context)
        } label: {
            HStack(spacing: 12) {
                TrackArtwork(track: track)
                    .frame(width: 44, height: 44)
                    .clipShape(RoundedRectangle(cornerRadius: AppTheme.Radius.small, style: .continuous))
                VStack(alignment: .leading, spacing: 3) {
                    Text(track.work)
                        .font(.subheadline.weight(.semibold))
                        .foregroundStyle(isCurrent ? AppTheme.accentText : Color.primary)
                        .lineLimit(1)
                    Text(track.composer).font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                Spacer()
                if isPlaying {
                    Image(systemName: "waveform")
                        .foregroundStyle(AppTheme.accentText)
                        .accessibilityHidden(true)
                }
                Image("PlayerFavorite")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 26, height: 26)
                    .accessibilityHidden(true)
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(track.accessibilitySummary(isCurrent: isCurrent, isPlaying: isPlaying))
        .accessibilityIdentifier("favorite.\(track.id)")
    }
}

struct AboutView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Músicas para Estudar")
                    .font(AppTheme.display(22, weight: .bold))
                Text("Uma curadoria offline de música clássica para foco, leitura e descanso. Sem anúncios, sem conta e sem coleta de dados.")
                    .foregroundStyle(.secondary)
                Label("100% offline", systemImage: "wifi.slash")
                Label("Sem coleta de dados", systemImage: "hand.raised")
                Label("Sem anúncios", systemImage: "nosign")
                    .foregroundStyle(.secondary)
            }
            .padding()
        }
        .navigationTitle("Sobre")
        .navigationBarTitleDisplayMode(.inline)
    }
}
