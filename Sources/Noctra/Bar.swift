import SwiftUI

struct Bar: View {
  @ObservedObject var s: Session
  var reveal: () -> Void = {}
  @Environment(\.colorScheme) var scheme
  @Environment(\.accessibilityReduceMotion) var reduce
  @AppStorage("english") var english = false
  var dark: Bool { scheme == .dark }
  var accent: Color {
    dark ? Color(red: 0.78, green: 0.71, blue: 1) : Color(red: 0.38, green: 0.26, blue: 0.83)
  }
  var fill: Color { dark ? Color(red: 0.13, green: 0.13, blue: 0.18) : .white }
  var controls: Controls { Controls(s: s, compact: true) }
  func show(_ page: Int? = nil) {
    reveal()
    if let page { s.page = page }
    s.info = page != nil
  }
  var issue: Bool {
    !s.busy
      && (s.needsRecovery || !s.serviceReady || s.connectionFailed || s.health.blocked
        || s.blocker != nil
        || !s.jobValid)
  }
  var badge: String {
    if s.busy {
      return s.ending ? tr("Завершение") : s.active ? tr("Сеанс идёт") : tr("Подготовка")
    }
    if s.configuring { return tr("Проверяю службу…") }
    if s.needsRecovery { return tr("Проверь настройки сна") }
    if !s.serviceReady { return tr("Нужна настройка") }
    if s.connectionFailed { return tr("Нет связи") }
    return issue ? tr("Запуск недоступен") : tr("Готово к запуску")
  }
  var hint: (String, String, String) {
    if s.needsRecovery {
      return (
        "exclamationmark.triangle", tr("Не удалось вернуть настройки сна"),
        tr("Оставь крышку открытой. Открой Noctra для восстановления.")
      )
    }
    if s.busy {
      if s.ending { return ("hourglass", s.menuTitle, tr("Дождись завершения сеанса.")) }
      if s.active {
        return ("laptopcomputer", tr("Можно закрыть крышку"), tr("Разблокировка завершит сеанс."))
      }
      if s.countdown > 0 {
        return (
          "lock", tr("Блокировка через ") + String(s.countdown) + tr(" с"),
          tr("Закрой крышку после сигнала")
        )
      }
      return (
        "lock", s.connected ? tr("Дождись сигнала") : tr("Подключаюсь к службе сна…"),
        s.connected && (!s.lockEnabled || s.lockFallback)
          ? tr("Нажми Control + Command + Q") : tr("Если сигнала нет, оставь крышку открытой.")
      )
    }
    if !s.serviceReady {
      return (
        "lock.shield", tr("Разреши службу Noctra"),
        s.serviceError
          ?? (s.approvalNeeded
            ? tr(
              "Открой «Объекты входа и расширения» и разреши Noctra работать в фоне. Затем вернись сюда."
            ) : tr("Служба нужна для работы Mac с закрытой крышкой."))
      )
    }
    if s.connectionFailed {
      return (
        "exclamationmark.triangle", tr("Служба не отвечает"),
        s.serviceError ?? tr("Сеанс не запущен. Экран останется разблокированным.")
      )
    }
    if !s.busy && s.health.blocked {
      return ("exclamationmark.triangle", tr("Запуск недоступен"), s.health.label)
    }
    if let why = s.blocker { return ("bolt.slash", tr("Запуск недоступен"), why) }
    if !s.jobValid { return ("clock", tr("Процесс уже завершён"), tr("Выбери длительность")) }
    if s.showReport, let r = s.reports.first {
      let delta =
        r.initial.flatMap { a in r.final.map { String(format: "%+d", $0 - a) + " %" } } ?? "—"
      return (
        "chart.bar", r.reason,
        Report.clock(r.duration) + " · " + tr("Батарея") + " " + delta + "\nCPU max "
          + (r.high.map { String($0) + " °C" } ?? "—")
      )
    }
    return (
      "macbook.gen2", tr("Закрой крышку после сигнала"),
      s.result
        ?? (s.lockEnabled
          ? tr("Сначала Noctra заблокирует экран. Разблокировка завершит сеанс.")
          : tr("Нажми Control + Command + Q и дождись сигнала."))
    )
  }
  var startTitle: String {
    if s.configuring { return tr("Проверяю службу…") }
    if s.mode != .timer { return s.actionLabel }
    return s.unlimited ? tr("Включить без таймера") : tr("Включить на ") + controls.duration
  }
  @ViewBuilder var action: some View {
    if s.needsRecovery {
      controls.primary(tr("Открыть Noctra"), "macwindow") { show() }
    } else if s.busy {
      controls.primary(
        s.active ? tr("Завершить сеанс") : tr("Отменить запуск"), "stop.fill", disabled: s.ending
      ) { s.stop(tr("Остановлено вручную")) }
    } else if !s.serviceReady {
      controls.primary(
        s.approvalNeeded ? tr("Открыть настройки macOS") : tr("Подключить службу"), "lock.shield",
        disabled: s.configuring
      ) { s.configureService() }
    } else if s.connectionFailed {
      controls.primary(tr("Исправить"), "arrow.clockwise", disabled: s.configuring) { show(3) }
    } else if s.health.blocked {
      controls.primary(tr("Проверить снова"), "arrow.clockwise", disabled: s.configuring) {
        s.checkService()
      }
    } else if s.blocker != nil {
      controls.primary(tr("Защита"), "shield") { show(2) }
    } else {
      controls.primary(
        startTitle, s.lockEnabled ? "lock" : "power", disabled: s.configuring || !s.jobValid
      ) { s.startSelected() }
    }
  }
  @ViewBuilder var choices: some View {
    if s.busy {
      Text(s.menuTitle).font(.headline)
      Text(
        s.active
          ? (s.unlimited ? s.elapsedText : s.clockText)
          : s.countdown > 0 ? String(s.countdown) : "···"
      ).font(.system(size: 32, weight: .medium, design: .rounded)).monospacedDigit()
        .foregroundStyle(accent).frame(maxWidth: .infinity)
    } else {
      HStack {
        Text(tr("Длительность")).font(.headline)
        Spacer()
        Button {
          show(4)
        } label: {
          Text(tr("Другие режимы")) + Text("  ›")
        }.foregroundStyle(accent).fontWeight(.medium)
      }.frame(height: 20)
      if s.mode == .timer {
        HStack(spacing: 2) {
          ForEach(LidGuard.durations, id: \.self) { m in
            let chosen = s.minutes == m
            Button {
              s.select(m)
            } label: {
              Text(m == 0 ? "∞" : m == 30 ? tr("30 мин") : String(m / 60) + tr(" ч"))
                .font(.system(size: m == 0 ? 20 : 13, weight: chosen ? .semibold : .regular))
                .foregroundStyle(chosen ? accent : Color.primary)
                .frame(maxWidth: .infinity).frame(height: 32)
                .background(
                  chosen ? (dark ? Color.white.opacity(0.13) : Color.white) : .clear,
                  in: RoundedRectangle(cornerRadius: 9)
                ).contentShape(Rectangle())
            }.accessibilityLabel(m == 0 ? tr("Без таймера") : String(m) + tr(" мин"))
              .accessibilityAddTraits(chosen ? .isSelected : [])
          }
        }.padding(4).background(
          Color.secondary.opacity(0.11), in: RoundedRectangle(cornerRadius: 12))
      } else {
        HStack {
          Text(s.mode == .task ? s.job?.name ?? "—" : tr("До ") + Daily.label(s.untilMinute))
          Spacer()
          Button(tr("Вернуть таймер")) { s.select(s.minutes) }.foregroundStyle(accent)
        }.frame(height: 40)
      }
    }
  }
  var body: some View {
    let h = hint
    let tint: Color =
      issue ? (dark ? .orange : .brown) : (dark ? .mint : Color(red: 0.03, green: 0.45, blue: 0.31))
    VStack(alignment: .leading, spacing: 0) {
      HStack {
        Button {
          show()
        } label: {
          HStack {
            Image(nsImage: Bat.artwork).resizable().frame(width: 34, height: 34)
              .rotationEffect(.degrees(s.active ? -10 : 0)).animation(
                reduce ? nil : .spring(duration: 0.38), value: s.active)
            Text("Noctra").font(.system(size: 17, weight: .bold))
          }
        }
        Spacer()
        Text(badge).font(.system(size: 12, weight: .medium)).foregroundStyle(tint).padding(
          .horizontal, 10
        ).padding(.vertical, 6).background(tint.opacity(0.12), in: Capsule())
      }.frame(height: 34)
      Text(tr("Работа с закрытой крышкой")).font(.system(size: 19, weight: .bold)).padding(.top, 16)
        .padding(.bottom, 10)
      HStack(spacing: 12) {
        Image(systemName: h.0).font(.title2)
        VStack(alignment: .leading, spacing: 5) {
          Text(h.1).font(.system(size: 15, weight: .semibold)).lineLimit(2)
          Text(h.2).font(.system(size: 14)).lineSpacing(2).lineLimit(3).minimumScaleFactor(0.85)
        }
      }.padding(.horizontal, 14).frame(maxWidth: .infinity, alignment: .leading).frame(height: 96)
        .foregroundStyle(issue ? tint : dark ? accent : Color(red: 0.21, green: 0.16, blue: 0.40))
        .background((issue ? tint : accent).opacity(0.09), in: RoundedRectangle(cornerRadius: 15))
        .help(h.2)
      VStack(alignment: .leading, spacing: 13) { choices }.frame(height: 110)
      action.frame(height: 44)
      if !s.compactMenu { Metrics(s: s, compact: true).frame(height: 116) }
      Spacer(minLength: 0)
      Divider().padding(.bottom, 14)
      HStack {
        Button {
          show(1)
        } label: {
          Label(tr("Журнал"), systemImage: "clock.arrow.circlepath")
        }
        Spacer()
        Button {
          show(0)
        } label: {
          Label(tr("Настройки"), systemImage: "slider.horizontal.3")
        }
        Spacer()
        Button {
          NSApp.terminate(nil)
        } label: {
          Label(tr("Выход"), systemImage: "power")
        }.disabled(s.busy || s.needsRecovery)
      }.foregroundStyle(.secondary).font(.system(size: 13))
    }.buttonStyle(.plain).padding(20).frame(
      width: Tray.size.width, height: s.compactMenu ? Tray.small.height : Tray.size.height
    ).background(fill).clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous)).id(english)
  }
}
