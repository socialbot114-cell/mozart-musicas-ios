import Foundation
import Combine
import UserNotifications

@MainActor
final class FocusStore: ObservableObject {
    @Published private(set) var completedMinutes: Int
    @Published private(set) var sessions: Int
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        completedMinutes = defaults.integer(forKey: "focus.completedMinutes")
        sessions = defaults.integer(forKey: "focus.sessions")
    }

    func record(minutes: Int) {
        completedMinutes += minutes
        sessions += 1
        defaults.set(completedMinutes, forKey: "focus.completedMinutes")
        defaults.set(sessions, forKey: "focus.sessions")
    }

    /// Registra o fim de uma sessão uma única vez. `endedAt` é o instante previsto do fim (o mesmo valor
    /// de focus.endDate). Chamadas repetidas com o mesmo fim (onAppear, scenePhase, outra instância da tela)
    /// são ignoradas, inclusive depois de reabrir o app. Retorna false quando nada foi registrado.
    @discardableResult
    func recordCompletion(minutes: Int, endedAt: TimeInterval) -> Bool {
        guard endedAt > 0, defaults.double(forKey: Self.lastCompletedEndKey) != endedAt else { return false }
        defaults.set(endedAt, forKey: Self.lastCompletedEndKey)
        record(minutes: minutes)
        return true
    }

    private static let lastCompletedEndKey = "focus.lastCompletedEnd"
}

/// Resumo de Foco com singular e plural corretos: "1 minuto estudado · 1 sessão", "50 minutos estudados · 2 sessões".
enum FocusFormat {
    static func summary(minutes: Int, sessions: Int) -> String {
        let minuteText = minutes == 1 ? "1 minuto estudado" : "\(minutes) minutos estudados"
        let sessionText = sessions == 1 ? "1 sessão" : "\(sessions) sessões"
        return "\(minuteText) · \(sessionText)"
    }
}

/// Aviso local ao fim de uma sessão de Foco. A permissão é pedida só quando o usuário
/// toca em Começar; se ela for negada, nada é agendado e o timer segue normalmente.
enum FocusNotifications {
    static let endIdentifier = "focus.session.end"

    static func scheduleEnd(in seconds: Int, minutes: Int) async {
        guard seconds > 0 else { return }
        let center = UNUserNotificationCenter.current()
        let granted = (try? await center.requestAuthorization(options: [.alert, .sound])) ?? false
        guard granted, !Task.isCancelled else { return }

        let unit = minutes == 1 ? "minuto" : "minutos"
        let content = UNMutableNotificationContent()
        content.title = "Sessão concluída"
        content.body = "Hora de uma pausa. Você estudou \(minutes) \(unit)."
        content.sound = .default

        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: TimeInterval(seconds), repeats: false)
        let request = UNNotificationRequest(identifier: endIdentifier, content: content, trigger: trigger)
        try? await center.add(request)
    }

    static func cancelEnd() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: [endIdentifier])
    }
}
