import ServiceManagement
import SwiftUI

enum Health: String {
  case unknown, ready, offline, disabled, unreadable, inactive
  static func mayRegister(_ status: SMAppService.Status) -> Bool {
    status == .notRegistered || status == .notFound
  }
  static func classify(_ flag: String, ready: Bool) -> Health {
    switch flag {
    case "0": return ready ? .ready : .offline
    case "1": return .disabled
    default: return .unreadable
    }
  }
  var blocked: Bool { self == .disabled || self == .unreadable }
  var label: String {
    switch self {
    case .ready: return tr("Служба отвечает. Сон разрешён.")
    case .offline: return tr("Нет связи со службой. Подключи её заново.")
    case .inactive: return tr("Служба не подключена")
    case .unknown: return tr("Не проверено")
    case .disabled: return tr("Сон уже отключён. Заверши другой сеанс и повтори проверку.")
    case .unreadable: return tr("Не удалось прочитать настройки сна. Повтори проверку.")
    }
  }
}

extension Session {
  func inspectApps() {
    let ids = Set(NSWorkspace.shared.runningApplications.compactMap(\.bundleIdentifier))
    let clam = ids.contains("app.clamdown")
    let other = !ids.isDisjoint(with: ["com.if.Amphetamine", "info.marcel-dierkes.KeepingYouAwake"])
    if conflict != clam { conflict = clam }
    if possibleConflict != other { possibleConflict = other }
  }
  func applyHealth(_ state: Health) {
    if health != state && state != .ready { record(state.label) }
    health = state
    checkedAt = Date()
    connectionFailed = state == .offline
    serviceError = state == .offline ? state.label : nil
  }
  func checkService() {
    guard !busy, !configuring, !needsRecovery else { return }
    configuring = true
    syncService()
    inspectApps()
    power = Power.read()
    Task {
      var flag = await sleepFlag()
      var ready = false
      if serviceReady && flag == "0" {
        for attempt in 0..<2 {
          if attempt > 0 { try? await Task.sleep(nanoseconds: 450_000_000) }
          let client = SleepClient()
          ready = await client?.ready() == true
          client?.close()
          if ready { break }
        }
        if !ready { flag = await sleepFlag() }
      }
      syncService()
      applyHealth(!serviceReady && flag == "0" ? .inactive : Health.classify(flag, ready: ready))
      configuring = false
    }
  }
  var diagnosticText: String {
    // No OS error messages, names, timestamps, paths, PIDs, or raw event text.
    let thermal = ProcessInfo.processInfo.thermalState.rawValue
    let source = power.map { $0.ac ? "ac" : "battery" } ?? "unknown"
    let state = busy ? (ending ? "stopping" : active ? "active" : "starting") : "idle"
    let check = busy || configuring ? "pending" : health.rawValue
    return [
      "Noctra 0.7.0", "macOS major \(ProcessInfo.processInfo.operatingSystemVersion.majorVersion)",
      "service \(serviceState.rawValue)", "check \(check)", "session \(state)",
      "recovery \(needsRecovery)", "thermal \(thermal)", "source \(source)",
      "powerBlocked \(power?.stopReason(battery:onBattery,limit:limit) != nil)",
      "conflict \(conflict)", "possibleConflict \(possibleConflict)",
    ].joined(separator: "\n") + "\n"
  }
  func exportDiagnostics() {
    exportError = nil
    let panel = NSSavePanel()
    panel.nameFieldStringValue = "Noctra-diagnostics.txt"
    let text = diagnosticText
    panel.begin { [weak self] response in
      guard response == .OK, let url = panel.url else { return }
      do { try text.write(to: url, atomically: true, encoding: .utf8) } catch {
        self?.exportError = tr("Не удалось сохранить отчёт.")
      }
    }
  }
}

struct HealthView: View {
  @ObservedObject var s: Session
  func row(_ title: String, _ detail: String, _ ok: Bool?) -> some View {
    HStack {
      Image(
        systemName: ok == nil
          ? "minus.circle" : ok == true ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
      )
      .foregroundStyle(ok == nil ? Color.secondary : ok == true ? .green : .orange)
      Text(tr(title))
      Spacer()
      Text(detail).foregroundStyle(.secondary)
    }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 12) {
      HStack {
        Text(tr("Состояние системы")).font(.headline)
        Spacer()
        if s.configuring {
          ProgressView().controlSize(.small)
        } else if let at = s.checkedAt, !s.busy {
          Text(tr("Проверено в ") + at.formatted(date: .omitted, time: .standard)).font(.caption)
            .foregroundStyle(.secondary)
        }
      }
      let known = s.health == .ready || s.health == .offline
      let connected = s.busy ? s.active : known && s.health == .ready
      let checkable = !s.configuring && (s.busy ? s.active : known)
      let heat = ProcessInfo.processInfo.thermalState.rawValue
      let hot = heat >= ProcessInfo.ThermalState.serious.rawValue
      let supply =
        s.power.map { tr($0.ac ? "От сети" : "Батарея") + " · \($0.percent)%" }
        ?? tr("Нет данных питания")
      Group {
        row(
          "Служба",
          s.serviceReady
            ? tr("Служба разрешена")
            : s.approvalNeeded ? tr("Ожидает разрешения") : tr("Служба не подключена"),
          s.serviceReady)
        row(
          "Соединение",
          !checkable ? tr("Не проверено") : connected ? tr("Есть связь") : tr("Нет связи"),
          checkable ? connected : nil)
        row(
          "Управление сном",
          s.needsRecovery
            ? tr("Проверь настройки сна")
            : s.busy
              ? s.menuTitle
              : s.configuring
                ? tr("Проверяю службу…")
                : s.health == .ready
                  ? tr("Доступно")
                  : s.health == .unknown ? tr("Не проверено") : tr("Запуск недоступен"),
          s.needsRecovery
            ? false
            : s.active
              ? true : s.busy || s.configuring || s.health == .unknown ? nil : s.health == .ready)
        row(
          "Нагрев по данным macOS",
          hot ? tr("Сильный нагрев") : heat == 1 ? tr("Умеренный") : tr("В норме"), !hot)
        row(
          "Питание", supply, s.power.map { $0.ac || (s.onBattery && $0.percent > s.limit) } ?? false
        )
        row(
          "Конфликты",
          s.conflict
            ? "ClamDown"
            : s.possibleConflict
              ? tr("Возможны")
              : s.health == .disabled ? tr("Сон уже отключён") : tr("Известных нет"),
          !s.conflict && !s.possibleConflict && s.health != .disabled)
      }.font(.callout)
      Divider()
      if let message = s.serviceError ?? (s.health.blocked ? s.health.label : s.blocker) {
        Text(message).font(.callout).lineLimit(3).help(message)
      } else if s.possibleConflict {
        Text(tr("Запущена другая утилита сна. Проверь её режим перед запуском.")).font(.callout)
      }
      HStack {
        Button(tr("Проверить снова")) { s.checkService() }
        if !s.serviceReady || s.connectionFailed {
          Button(
            s.approvalNeeded
              ? tr("Открыть настройки macOS") : s.serviceReady ? tr("Исправить") : tr("Подключить")
          ) {
            s.configureService(repair: s.serviceReady)
          }
        }
        Spacer()
        if s.serviceReady || s.approvalNeeded {
          Button(tr("Отключить службу")) { s.configureService(remove: true) }
        }
      }.disabled(s.busy || s.needsRecovery || s.configuring)
      Text(
        tr("При переустановке приложения или отзыве разрешения macOS может запросить его повторно.")
      ).font(.caption).foregroundStyle(.secondary)
      Button(tr("Экспорт диагностики")) { s.exportDiagnostics() }.disabled(s.configuring)
      if let error = s.exportError { Text(error) }
      Text(
        tr(
          "Отчёт не содержит имён, путей и текста журнала. Файл сохраняется только по твоему выбору."
        )
      ).font(.caption).foregroundStyle(.secondary)
    }.onAppear { if Bundle.main.bundleIdentifier == "local.noctra.preview" { s.checkService() } }
  }
}
