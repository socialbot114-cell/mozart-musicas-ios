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
