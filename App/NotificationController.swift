import AgentBarCore
import Foundation
import UserNotifications

@MainActor
final class NotificationController {
    private(set) var authorizationDenied = false

    func prepare(enabled: Bool) {
        guard enabled else { return }
        Task {
            let settings = await UNUserNotificationCenter.current().notificationSettings()
            switch settings.authorizationStatus {
            case .denied:
                authorizationDenied = true
            case .notDetermined:
                let granted = (try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])) ?? false
                authorizationDenied = !granted
            default:
                authorizationDenied = false
            }
        }
    }

    func post(session: SessionRecord, hideNames: Bool, hideDetails: Bool) {
        guard !authorizationDenied else { return }
        let content = UNMutableNotificationContent()
        let text = NotificationPolicy.notificationBody(
            session: session,
            hideNames: hideNames,
            hideDetails: hideDetails
        )
        content.title = text.title
        content.body = text.body
        content.sound = .default
        let request = UNNotificationRequest(
            identifier: "\(session.id).\(session.state.rawValue).\(session.lastEventID)",
            content: content,
            trigger: nil
        )
        UNUserNotificationCenter.current().add(request)
    }
}
