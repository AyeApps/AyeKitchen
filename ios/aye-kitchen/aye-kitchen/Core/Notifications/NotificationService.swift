import Foundation
import KitchenDomain
import Observation
import UserNotifications

/// Pedido que se debe abrir porque la persona tocó una notificación.
@Observable
final class PendingOrderRouter {
    static let shared = PendingOrderRouter()
    var orderId: String?
    private init() {}
}

/// Permiso de notificaciones de iOS.
enum NotificationPermission: Equatable {
    case notDetermined, allowed, denied
}

/// Programa las notificaciones locales con los recordatorios de KitchenKit. Todo ocurre en el
/// teléfono: no se envía nada a ningún servidor.
@MainActor
@Observable
final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    static let shared = NotificationService()

    private(set) var permission: NotificationPermission = .notDetermined

    @ObservationIgnored private var debounceTask: Task<Void, Never>?
    @ObservationIgnored private var isScheduling = false
    @ObservationIgnored private var needsAnotherPass = false
    @ObservationIgnored private let ownPrefixes = ["delivery.", "shortage.", "lowstock."]

    private override init() {
        super.init()
    }

    #if DEBUG
    /// Para previews: un estado simulado que no pide permisos reales.
    static func preview(_ permission: NotificationPermission) -> NotificationService {
        let service = NotificationService()
        service.permission = permission
        return service
    }
    #endif

    /// Se llama al arrancar la app para recibir las notificaciones tocadas.
    func configure() {
        UNUserNotificationCenter.current().delegate = self
    }

    // MARK: Permiso

    func refreshPermission() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .notDetermined: permission = .notDetermined
        case .denied: permission = .denied
        default: permission = .allowed
        }
    }

    /// Pide el permiso de iOS (alerta y sonido, sin insignia).
    func requestAuthorization() async {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        await refreshPermission()
        scheduleRefresh()
    }

    /// Hay que mostrar la pregunta inicial.
    var shouldAskInitially: Bool {
        permission == .notDetermined && !ReminderPreferencesStore.shared.didAskInitially
    }

    // MARK: Programar

    /// Reprograma un segundo después del último aviso, para no repetirlo con varios cambios seguidos.
    func scheduleRefresh() {
        debounceTask?.cancel()
        debounceTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            await self?.reschedule()
        }
    }

    /// Reprograma ya (al arrancar, al volver o al irse a segundo plano).
    func refreshNow() {
        debounceTask?.cancel()
        debounceTask = Task { [weak self] in
            await self?.reschedule()
        }
    }

    func reschedule() async {
        if isScheduling {
            needsAnotherPass = true
            return
        }
        isScheduling = true
        defer { isScheduling = false }
        repeat {
            needsAnotherPass = false
            await performSchedule()
        } while needsAnotherPass
    }

    private func performSchedule() async {
        let store = LocalStore.shared
        guard store.state == .ready else { return }
        await refreshPermission()
        let center = UNUserNotificationCenter.current()

        let pending = await center.pendingNotificationRequests()
        let ownIds = pending.map(\.identifier).filter { id in ownPrefixes.contains { id.hasPrefix($0) } }
        center.removePendingNotificationRequests(withIdentifiers: ownIds)

        guard permission == .allowed else { return }

        let reminders = store.data.localReminders(
            preferences: ReminderPreferencesStore.shared.preferences,
            now: Date()
        )
        let calendar = Calendar.current
        for reminder in reminders {
            let content = UNMutableNotificationContent()
            content.title = reminder.title
            content.body = reminder.body
            content.sound = .default
            if let orderId = reminder.orderId {
                content.userInfo = ["orderId": orderId]
            }
            let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: reminder.date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            let request = UNNotificationRequest(identifier: reminder.id, content: content, trigger: trigger)
            try? await center.add(request)
        }
    }

    // MARK: UNUserNotificationCenterDelegate

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse
    ) async {
        guard let orderId = response.notification.request.content.userInfo["orderId"] as? String else { return }
        await MainActor.run {
            AppRouter.shared.selectedTab = .orders
            PendingOrderRouter.shared.orderId = orderId
        }
    }
}
