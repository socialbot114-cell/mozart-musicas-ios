import SwiftUI
import UIKit

struct FocusView: View {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var store = FocusStore()
    @AppStorage("focus.endDate") private var endDateInterval = 0.0
    @AppStorage("focus.durationMinutes") private var minutes = 25
    @AppStorage("focus.sessionMinutes") private var sessionMinutes = 25
    @AppStorage("focus.studyObject") private var selectedStudyObject = "BooksStack"
    @State private var remaining: Int
    @State private var running = false
    @State private var notificationTask: Task<Void, Never>? = nil
    private let timer = Timer.publish(every: 1, on: .main, in: .common).autoconnect()

    init() {
        // Mostrador inicial segue a duração salva no seletor, para não divergir do registro.
        let storedMinutes = UserDefaults.standard.integer(forKey: "focus.durationMinutes")
        _remaining = State(initialValue: (storedMinutes > 0 ? storedMinutes : 25) * 60)
    }

    private var currentStudyObject: StudyObjectArtwork {
        ArtworkCatalog.studyObjects.first { $0.assetName == selectedStudyObject } ?? ArtworkCatalog.studyObjects[0]
    }

    private var remainingAccessibilityLabel: String {
        let minutesPart = remaining / 60
        let secondsPart = remaining % 60
        let minuteUnit = minutesPart == 1 ? "minuto" : "minutos"
        let secondUnit = secondsPart == 1 ? "segundo" : "segundos"
        return "Tempo restante: \(minutesPart) \(minuteUnit) e \(secondsPart) \(secondUnit)"
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 20) {
                Text("Prepare seu espaço e comece com calma")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)

                ZStack {
                    RoundedRectangle(cornerRadius: 28, style: .continuous)
                        .fill(LinearGradient(colors: [AppTheme.ink, AppTheme.accent.opacity(0.9)], startPoint: .topLeading, endPoint: .bottomTrailing))
                    Image("LeafBranch")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 130, height: 130)
                        .opacity(0.16)
                        .rotationEffect(.degrees(-16))
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                        .padding(4)
                        .accessibilityHidden(true)
                    Image("BlackBow")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 68, height: 68)
                        .opacity(0.28)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                        .padding(12)
                        .accessibilityHidden(true)
                    Image(currentStudyObject.assetName)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 180, height: 142)
                        .accessibilityHidden(true)
                }
                .frame(height: 166)

                Text(String(format: "%02d:%02d", remaining / 60, remaining % 60))
                    .font(.system(.largeTitle, design: .rounded).weight(.light))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .accessibilityLabel(remainingAccessibilityLabel)

                Picker("Duração da sessão", selection: $minutes) {
                    ForEach([25, 50, 90], id: \.self) { Text("\($0) min").tag($0) }
                }
                .pickerStyle(.segmented)
                .disabled(running)
                .onChange(of: minutes) { _, value in remaining = value * 60 }

                HStack(spacing: 12) {
                    Button(running ? "Pausar" : "Começar") { toggleTimer() }
                        .buttonStyle(.borderedProminent)
                        .controlSize(.large)
                        .tint(AppTheme.accent)
                        .frame(minHeight: 44)
                        .accessibilityHint(running ? "Pausa a contagem regressiva" : "Inicia a contagem regressiva")

                    if canReset {
                        Button("Reiniciar") { resetTimer() }
                            .buttonStyle(.bordered)
                            .controlSize(.large)
                            .tint(AppTheme.accent)
                            .frame(minHeight: 44)
                            .accessibilityHint("Volta a contagem para a duração escolhida")
                            .accessibilityIdentifier("focus.reset")
                    }
                }

                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 8) {
                        Image("Quill")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 22, height: 22)
                            .accessibilityHidden(true)
                        Text("Escolha um detalhe para estudar")
                            .font(.headline)
                    }

                    ScrollView(.horizontal, showsIndicators: false) {
                        LazyHStack(spacing: 10) {
                            ForEach(ArtworkCatalog.studyObjects) { item in
                                let isSelected = selectedStudyObject == item.assetName
                                Button {
                                    selectedStudyObject = item.assetName
                                } label: {
                                    VStack(spacing: 5) {
                                        Image(item.assetName)
                                            .resizable()
                                            .scaledToFit()
                                            .frame(width: 56, height: 56)
                                            .accessibilityHidden(true)
                                        Text(item.name)
                                            .font(.caption2.weight(.medium))
                                            .foregroundStyle(.primary)
                                            .lineLimit(1)
                                    }
                                    .frame(width: 78, height: 88)
                                    .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                                    .overlay {
                                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                                            .strokeBorder(isSelected ? AppTheme.accent : .clear, lineWidth: 2)
                                    }
                                }
                                .buttonStyle(.plain)
                                .accessibilityLabel("Selecionar \(item.name)")
                                .accessibilityValue(isSelected ? "Selecionado" : "")
                                .accessibilityIdentifier("focus.object.\(item.id)")
                            }
                        }
                    }
                }

                Image("GoldDivider")
                    .resizable()
                    .scaledToFit()
                    .frame(height: 24)
                    .accessibilityHidden(true)

                Text(FocusFormat.summary(minutes: store.completedMinutes, sessions: store.sessions))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: 560)
            .padding()
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground).ignoresSafeArea())
        .navigationTitle("Foco")
            .onAppear { restoreTimer() }
            .onChange(of: scenePhase) { _, phase in if phase == .active { restoreTimer() } }
            .onReceive(timer) { now in if running { updateRemaining(at: now) } }
    }

    private func toggleTimer() {
        if running {
            updateRemaining(at: Date())
            running = false
            endDateInterval = 0
            notificationTask?.cancel()
            notificationTask = nil
            FocusNotifications.cancelEnd()
        } else {
            let seconds = remaining
            let sessionLength = minutes
            endDateInterval = Date().addingTimeInterval(TimeInterval(seconds)).timeIntervalSince1970
            sessionMinutes = sessionLength
            running = true
            notificationTask?.cancel()
            notificationTask = Task {
                await FocusNotifications.scheduleEnd(in: seconds, minutes: sessionLength)
            }
        }
    }

    /// Reiniciar aparece só com a sessão pausada e tempo já decorrido.
    private var canReset: Bool {
        !running && remaining != minutes * 60
    }

    private func restoreTimer() {
        guard endDateInterval > 0 else { return }
        running = true
        updateRemaining(at: Date())
    }

    private func resetTimer() {
        guard !running else { return }
        endDateInterval = 0
        remaining = minutes * 60
        notificationTask?.cancel()
        notificationTask = nil
        FocusNotifications.cancelEnd()
    }

    private func updateRemaining(at date: Date) {
        guard endDateInterval > 0 else { return }
        let endedAt = endDateInterval
        remaining = max(0, Int(ceil(endedAt - date.timeIntervalSince1970)))
        if remaining == 0 {
            // Zera o fim antes de registrar: onAppear e scenePhase podem chamar restoreTimer de novo sem achar sessão ativa.
            endDateInterval = 0
            running = false
            notificationTask?.cancel()
            notificationTask = nil
            FocusNotifications.cancelEnd()
            // A sessão conta uma única vez, mesmo que o fim seja reconhecido por mais de um caminho.
            if store.recordCompletion(minutes: sessionMinutes, endedAt: endedAt) {
                UINotificationFeedbackGenerator().notificationOccurred(.success)
            }
            remaining = minutes * 60
        }
    }
}
