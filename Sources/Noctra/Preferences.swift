import AppKit
import ServiceManagement
import UserNotifications

struct Preferences {
  let store: UserDefaults
  var duration: Int {
    let saved = store.object(forKey: "minutes") as? Int ?? 60
    return LidGuard.durations.contains(saved) ? saved : 60
  }
  var limit: Int {
    let value = store.integer(forKey: "limit")
    return [10, 20, 30, 40, 50].contains(value) ? value : 20
  }
  var autoLock: Bool { store.object(forKey: "autoLock") as? Bool ?? true }
  var events: [String] {
    (store.stringArray(forKey: "history") ?? []).prefix(100).map { String($0.prefix(420)) }
  }
}
extension Power {
  func stopReason(battery: Bool, limit: Int) -> String? {
    if thermal.rawValue >= ProcessInfo.ThermalState.serious.rawValue { return tr("Сильный нагрев") }
    if !ac && !battery { return tr("Подключи зарядку или разреши работу от батареи в настройках.") }
    if !ac && percent <= limit {
      return tr("Заряд не выше ") + String(limit) + tr("%. Подключи зарядку.")
    }
    return nil
  }
}
@MainActor extension Session {
  func changeLogin(_ enabled: Bool) {
    do {
      if enabled {
        try SMAppService.mainApp.register()
      } else {
        try SMAppService.mainApp.unregister()
      }
      login = SMAppService.mainApp.status == .enabled
      notice =
        SMAppService.mainApp.status == .requiresApproval
        ? tr("Разреши запуск Noctra в настройках macOS → Основные → Объекты входа.") : nil
    } catch { notice = tr("Не удалось изменить автозапуск. Проверь объекты входа в macOS.") }
  }
  func allowAlerts(_ enabled: Bool) {
    guard enabled else {
      alerts = false
      return
    }
    Task {
      do {
        alerts = try await UNUserNotificationCenter.current().requestAuthorization(options: [
          .alert, .sound,
        ])
      } catch { alerts = false }
      notice = alerts ? nil : tr("Разреши уведомления Noctra в настройках macOS.")
    }
  }
  func alert(_ text: String) {
    guard alerts else { return }
    let content = UNMutableNotificationContent()
    content.title = "Noctra"
    content.body = text
    let request = UNNotificationRequest(
      identifier: UUID().uuidString, content: content, trigger: nil)
    UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
  }
  func applyDock(_ hidden: Bool) {
    guard NSApp.setActivationPolicy(hidden ? .accessory : .regular) else { return }
    hideDock = hidden
    if !hidden { Bat.installDockIcon() }
  }
}
