import SwiftUI

private let violet = Color(red: 0.33, green: 0.24, blue: 0.79)
struct Controls: View {
  var modes: (() -> Void)? = nil
  @ObservedObject var s: Session
  var compact: Bool
  @Environment(\.colorScheme) var scheme
  var accent: Color { scheme == .dark ? Color(red: 0.76, green: 0.71, blue: 1) : violet }
  var duration: String {
    [30: tr("30 минут"), 60: tr("1 час"), 120: tr("2 часа"), 480: tr("8 часов")][s.minutes] ?? ""
  }
  func option(_ title: String, _ icon: String = "", _ selected: Bool, _ tap: @escaping () -> Void)
    -> some View
  {
    Button(action: tap) {
      HStack(spacing: 5) {
        if !icon.isEmpty && !compact { Image(systemName: icon) }
        Text(title).font(
          .system(
            size: title == "∞" ? 22 : compact ? 13 : 14, weight: selected ? .semibold : .regular)
        ).lineLimit(1).minimumScaleFactor(0.85).frame(height: 19)
      }
      .frame(maxWidth: .infinity).padding(.vertical, compact ? 9 : 12)
      .foregroundStyle(selected ? accent : Color.primary)
      .background(
        selected
          ? (scheme == .dark
            ? Color(red: 0.24, green: 0.21, blue: 0.36) : Color(red: 0.92, green: 0.9, blue: 1))
          : (scheme == .dark ? Color(white: 0.23) : Color(white: 0.94)),
        in: RoundedRectangle(cornerRadius: 11)
      )
      .overlay(
        RoundedRectangle(cornerRadius: 11).stroke(
          selected ? accent : Color.secondary.opacity(0.16), lineWidth: selected ? 1.6 : 1)
      )
      .contentShape(Rectangle())
    }.buttonStyle(.plain).accessibilityAddTraits(selected ? .isSelected : [])
  }
  func primary(_ title: String, _ icon: String, disabled: Bool = false, _ run: @escaping () -> Void)
    -> some View
  {
    Button(action: run) {
      Label(title, systemImage: icon).font(.system(size: compact ? 14 : 16, weight: .semibold))
        .foregroundStyle(.white).frame(maxWidth: .infinity).padding(.vertical, compact ? 11 : 14)
        .background(
          disabled ? Color.gray : s.busy ? Color(red: 0.72, green: 0.2, blue: 0.26) : violet,
          in: RoundedRectangle(cornerRadius: 13))
    }.buttonStyle(.plain).disabled(disabled)
  }
  var body: some View {
    VStack(alignment: .leading, spacing: compact ? 12 : 18) {
      HStack {
        HStack(spacing: 5) {
          Image(nsImage: Bat.artwork).resizable().interpolation(.high).frame(
            width: compact ? 30 : 37, height: compact ? 30 : 37
          ).accessibilityHidden(true)
          Text("Noctra")
        }.font(
          .system(size: compact ? 17 : 20, weight: .bold, design: .rounded)
        ).foregroundStyle(accent)
        Spacer()
        if let p = s.power {
          Label(
            (p.ac ? tr("От сети") : tr("Батарея")) + " · " + String(p.percent) + "%",
            systemImage: p.ac ? "bolt.fill" : "battery.50"
          ).font(.callout).foregroundStyle(.secondary)
        }
      }
      if s.needsRecovery {
        Text(tr("Не удалось вернуть настройки сна")).font(.headline)
        Text(
          tr(
            "Оставь Mac открытым. Если до запуска сон был разрешён, выполни в Терминале команду ниже."
          )
        ).fixedSize(horizontal: false, vertical: true)
        Text("sudo pmset -a disablesleep 0").font(.body.monospaced()).textSelection(.enabled)
        primary(tr("Обновить статус"), "arrow.clockwise") { s.recheck() }
      } else if s.connectionFailed && s.serviceReady && !s.busy {
        Text(tr("Нет связи со службой. Подключи её заново.")).font(.headline)
        if let message = s.serviceError { Text(message).lineLimit(3) }
        Spacer(minLength: 0)
        primary(tr("Переподключить службу"), "arrow.clockwise", disabled: s.configuring) {
          s.configureService(repair: true)
        }
      } else if !s.serviceReady && !s.busy {
        Text(s.approvalNeeded ? tr("Разреши службу Noctra") : tr("Запуск в один клик")).font(
          .title2.bold())
        Text(
          s.approvalNeeded
            ? tr(
              "Открой «Объекты входа и расширения» и разреши Noctra работать в фоне. Затем вернись сюда."
            )
            : tr(
              "Один раз разреши Noctra управлять сном Mac. После настройки экран будет блокироваться без повторного запроса пароля администратора."
            )
        ).fixedSize(horizontal: false, vertical: true)
        if let message = s.serviceError {
          Text(message).font(.callout).lineLimit(2).help(message)
        } else if !compact {
          Text(tr("Служба действует на этом Mac. Отключить её можно в разделе «Служба»."))
            .foregroundStyle(.secondary)
        }
        Spacer(minLength: 0)
        primary(
          s.configuring
            ? tr("Настройка…")
            : s.approvalNeeded ? tr("Открыть настройки macOS") : tr("Подключить службу"),
          "lock.shield", disabled: s.configuring
        ) { s.configureService() }
      } else if s.busy {
        Text(s.menuTitle).font(.title2.bold())
        if s.showsClock {
          Text(s.clockText).font(
            .system(size: compact ? 40 : 60, weight: .medium, design: .rounded)
          ).monospacedDigit().foregroundStyle(accent)
          GeometryReader { geo in
            let portion = min(1, max(0, 1 - Double(s.left) / Double(max(1, s.elapsed + s.left))))
            Capsule().fill(accent.opacity(0.15)).overlay(alignment: .leading) {
              Capsule().fill(accent).frame(width: geo.size.width * portion)
            }
          }.frame(height: 5).accessibilityHidden(true)
        }
        if s.unlimited && s.active {
          Text(s.elapsedText).font(
            .system(size: compact ? 36 : 44, weight: .medium, design: .rounded)
          ).monospacedDigit().foregroundStyle(accent)
        }
        if s.ending {
          Text(tr("Дождись завершения сеанса."))
        } else if !s.active {
          if s.countdown > 0 {
            Text(tr("Блокировка через ") + String(s.countdown) + tr(" с")).font(
              .title2.monospacedDigit())
          } else if !s.connected {
            Text(tr("Подключаюсь к службе сна…"))
          } else if s.lockEnabled && !s.lockFallback {
            Text(
              tr("Noctra блокирует экран. Дождись сигнала и закрой крышку.")
            )
          } else {
            Text(tr("Нажми Control + Command + Q и дождись сигнала."))
          }
          Text(tr("Если сигнала нет, оставь крышку открытой.")).font(.callout).foregroundStyle(
            .secondary)
        } else {
          Text(
            s.unlimited
              ? tr("Сеанс завершится при разблокировке экрана.")
              : tr("Разблокировка завершит сеанс.")
          ).font(.callout)
        }
        Spacer(minLength: 0)
        if !s.ending {
          primary(s.active ? tr("Завершить сеанс") : tr("Отменить запуск"), "stop.fill") {
            s.stop(tr("Остановлено вручную"))
          }
        }
      } else {
        Text(tr("Работа с закрытой крышкой")).font(
          .system(size: compact ? 18 : 24, weight: .semibold))
        VStack(alignment: .leading, spacing: 9) {
          HStack {
            Text(tr("Длительность")).font(.headline)
            Spacer()
            Button(tr("Режимы…")) {
              if let modes {
                modes()
              } else {
                s.page = 4
                s.info = true
              }
            }.buttonStyle(.plain).foregroundStyle(accent)
          }
          if s.mode == .timer {
            HStack(spacing: 8) {
              ForEach(LidGuard.durations, id: \.self) { m in
                option(
                  m == 0 ? "∞" : m == 30 ? tr("30 мин") : String(m / 60) + tr(" ч"), "",
                  s.minutes == m
                ) {
                  s.select(m)
                }.help(m == 0 ? tr("Без таймера") : String(m) + tr(" мин")).accessibilityLabel(
                  m == 0 ? tr("Без таймера") : String(m) + tr(" мин"))
              }
            }
          } else {
            HStack {
              if s.mode == .task {
                Text((s.job?.name ?? "") + " · " + String(s.job?.id ?? 0))
              } else {
                Text(tr("До ") + Daily.label(s.untilMinute))
              }
              Spacer()
              Button(tr("Вернуть таймер")) { s.select(s.minutes) }
            }.frame(height: compact ? 37 : 43)
          }
        }
        if !s.jobValid {
          Text(tr("Процесс уже завершён"))
        } else if let why = s.blocker {
          Label(why, systemImage: "bolt.slash").foregroundStyle(accent)
        } else {
          Text(
            s.lockEnabled
              ? tr("При запуске экран заблокируется автоматически. Закрой крышку после сигнала.")
              : tr("Нажми Control + Command + Q и закрой крышку после сигнала.")
          )
          .font(.system(size: compact ? 13 : 15)).lineSpacing(2).fixedSize(
            horizontal: false, vertical: true)
        }
        if s.showReport, let report = s.reports.first {
          Button(report.reason + " · " + Report.clock(report.duration) + "  ›") {
            s.page = 1
            s.info = true
          }.buttonStyle(.plain).foregroundStyle(accent).lineLimit(1)
        } else if let note = s.result {
          Text(note).foregroundStyle(accent).font(.callout).lineLimit(2).help(note)
        } else if !compact {
          Text(tr("Включи звук. Оставь Mac на столе. Разблокировка завершит сеанс.")).font(
            .callout
          ).foregroundStyle(.secondary)
        }
        Spacer(minLength: 0)
        primary(
          s.configuring
            ? tr("Проверяю службу…")
            : s.mode != .timer
              ? s.actionLabel
              : s.unlimited ? tr("Включить без таймера") : tr("Включить на ") + duration, "power",
          disabled: s.blocker != nil || !s.jobValid || s.configuring
        ) {
          s.startSelected()
        }
      }
    }
  }
}
struct Dashboard: View {
  @ObservedObject var s: Session
  var body: some View {
    VStack(alignment: .leading, spacing: 18) {
      if s.scheduled {
        Text(tr("Ежедневно ") + Daily.label(s.fromMinute) + " – " + Daily.label(s.toMinute)).font(
          .callout)
      }
      Controls(s: s, compact: false).frame(height: 360, alignment: .top)
      Metrics(s: s, compact: false)
      Divider()
      HStack(spacing: 20) {
        Button {
          s.page = 0
          s.info = true
        } label: {
          Label(tr("Настройки"), systemImage: "slider.horizontal.3")
        }
        Button {
          s.page = 1
          s.info = true
        } label: {
          Label(tr("Журнал"), systemImage: "clock.arrow.circlepath")
        }
        Spacer()
        if let p = s.power {
          Text(
            [
              tr("Нагрев в норме"), tr("Умеренный нагрев"), tr("Сильный нагрев"),
              tr("Критический нагрев"),
            ][
              min(3, p.thermal.rawValue)]
          ).foregroundStyle(.secondary)
        }
      }.buttonStyle(.plain)
    }.padding(26).frame(width: 478).background(Color(nsColor: .windowBackgroundColor)).sheet(
      isPresented: $s.info
    ) { details.id(english) }.id(english)
  }
  @AppStorage("english") var english = false
  var details: some View {
    VStack(alignment: .leading, spacing: 12) {
      Picker("", selection: $s.page) {
        Text(tr("Настройки")).tag(0)
        Text(tr("Режимы")).tag(4)
        Text(tr("Служба")).tag(3)
        Text(tr("Защита")).tag(2)
        Text(tr("Журнал")).tag(1)
      }.labelsHidden().pickerStyle(.segmented)
      if s.page == 4 {
        ScheduleView(s: s)
      } else if s.page == 0 {
        Toggle(tr("Автоматически блокировать экран"), isOn: $s.autoLock).disabled(
          s.scheduled || s.busy || LockScreen.function == nil)
        Text(
          s.lockEnabled
            ? tr("Noctra заблокирует экран после нажатия «Включить».")
            : tr("Для запуска нажми Control + Command + Q.")
        ).font(.callout).foregroundStyle(.secondary)
        Divider()
        Toggle(
          tr("Открывать при входе в macOS"), isOn: Binding(get: { s.login }, set: s.changeLogin))
        Toggle(tr("Скрывать значок в Dock"), isOn: Binding(get: { s.hideDock }, set: s.applyDock))
        Toggle(
          tr("Уведомлять о завершении и нагреве"),
          isOn: Binding(get: { s.alerts }, set: s.allowAlerts))
        Toggle(tr("Температура CPU в строке меню"), isOn: $s.showTemp)
        Toggle(
          tr("Датчики в меню"), isOn: Binding(get: { !s.compactMenu }, set: { s.compactMenu = !$0 })
        )
        Toggle(tr("Запуск правой кнопкой мыши"), isOn: $s.quick)
        Toggle(tr("Экономия энергии"), isOn: $s.economy).help(
          tr("Замеры каждые 15 секунд без температурных оповещений"))
        Toggle(tr("Горячие клавиши   ⌃⌥N  меню   ·   ⌃⌥J  журнал"), isOn: $s.shortcuts)
        LanguagePicker()
        UpdateView(s: s)
        if let text = s.notice { Text(text).font(.callout).foregroundStyle(.secondary) }
      } else if s.page == 3 {
        Label(
          s.serviceReady
            ? tr("Служба разрешена")
            : s.approvalNeeded ? tr("Ожидает разрешения") : tr("Служба не подключена"),
          systemImage: "lock.shield"
        ).font(.headline)
        Text(
          tr(
            "Служба временно отключает сон после блокировки экрана. Если связь с Noctra пропадёт, служба вернёт настройку сна."
          )
        )
        Text(
          tr(
            "При переустановке приложения или отзыве разрешения macOS может запросить его повторно."
          )
        ).foregroundStyle(.secondary)
        if let error = s.serviceError { Text(error).textSelection(.enabled).font(.callout) }
        HStack {
          if s.serviceReady { Button(tr("Проверить связь")) { s.checkService() } }
          if !s.serviceReady {
            Button(s.approvalNeeded ? tr("Открыть настройки macOS") : tr("Подключить")) {
              s.configureService()
            }
          }
          if s.approvalNeeded || s.serviceReady {
            Button(tr("Отключить службу")) { s.configureService(remove: true) }
          }
        }.disabled(s.busy || s.needsRecovery || s.configuring)
      } else if s.page == 2 {
        HStack {
          Text(tr("Профиль"))
          Button(tr("Только от сети")) { s.onBattery = false }
          Button(tr("Экономный")) {
            s.onBattery = true
            s.limit = 50
          }
          Button(tr("Долгая работа")) {
            s.onBattery = true
            s.limit = 20
          }
        }.disabled(s.busy)
        Toggle(tr("Разрешить работу от батареи"), isOn: $s.onBattery).disabled(s.busy)
        Picker(tr("Завершить сеанс при заряде"), selection: $s.limit) {
          ForEach([10, 20, 30, 40, 50], id: \.self) { i in Text(String(i) + "%").tag(i) }
        }.disabled(!s.onBattery || s.busy)
        Text(
          s.onBattery
            ? tr("При отключении питания Mac продолжит работу до выбранного порога.")
            : tr("При отключении зарядки сеанс завершится."))
        Divider()
        Text(
          tr(
            "Noctra разрешит сон при разблокировке экрана, сильном нагреве по данным macOS или потере связи с приложением."
          )
        )
        Picker(tr("Предупреждать при нагреве CPU"), selection: $s.warning) {
          Text(tr("Выкл.")).tag(0)
          ForEach([65, 70, 75, 80, 85, 90, 95], id: \.self) { v in Text(String(v) + " °C").tag(v) }
        }
        if s.warning > 0 && !s.alerts {
          Text(tr("Предупреждения пишутся в журнал. Для баннеров включи уведомления."))
        }
        Text(tr("Внешних экранов подключено — ") + String(s.externalCount))
        Text(tr("Вентиляторами управляет macOS. Показания CPU и GPU приблизительные.")).font(
          .callout
        )
        .foregroundStyle(.secondary)
      } else {
        HistoryView(s: s)
      }
      Spacer()
      HStack {
        Text("Noctra 0.6.0").foregroundStyle(.secondary)
        Spacer()
        Button(tr("Готово")) { s.info = false }.keyboardShortcut(.defaultAction)
      }
    }.padding(24).frame(width: 552, height: 584)
  }
}
#if DEBUG
  @MainActor func renderScreens() {
    let _ = NSApplication.shared
    for i in 0...12 {
      let s = Session()
      if i == 6 {
        s.power = Power(ac: true, percent: 85, thermal: .nominal)
        s.minutes = 60
      }
      if i == 2 { s.power = Power(ac: false, percent: 84, thermal: .nominal) }
      if i != 1 && i != 2 {
        s.serviceState = .enabled
      } else if i == 2 {
        s.serviceState = .requiresApproval
      }
      s.readings = Readings.read()
      s.elapsed = 2387
      if i == 3 {
        s.busy = true
        s.active = true
        s.left = 2648
      }
      if i == 4 { s.busy = true }
      if i == 5 { s.result = tr("Время истекло. Сон снова разрешён.") }

      if i == 0 || i == 7 { s.minutes = 0 }
      if i == 7 {
        s.busy = true
        s.active = true

        s.left = 2648
      }
      if i == 8 {
        s.status = tr("После подтверждения нажми Control + Command + Q")
        s.busy = true

      }
      if i > 8 { s.page = [0, 4, 2, 1][i - 9] }
      if i >= 9 {
        let host = NSHostingView(
          rootView: Dashboard(s: s).details.background(Color(nsColor: .windowBackgroundColor)))
        let window = NSWindow(
          contentRect: NSRect(x: 0, y: 0, width: 552, height: 584), styleMask: [.borderless],
          backing: .buffered, defer: false)
        window.contentView = host
        window.display()
        host.layoutSubtreeIfNeeded()
        let rep = NSBitmapImageRep(
          bitmapDataPlanes: nil, pixelsWide: 552, pixelsHigh: 584, bitsPerSample: 8,
          samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
          bytesPerRow: 0, bitsPerPixel: 0)!
        host.cacheDisplay(in: host.bounds, to: rep)
        try! rep.representation(using: .png, properties: [:])!.write(
          to: URL(fileURLWithPath: "screen-" + String(i) + ".png"))
        continue
      }
      let image = ImageRenderer(
        content: i >= 6
          ? AnyView(Bar(s: s).environment(\.colorScheme, i == 7 ? .dark : .light))
          : AnyView(Dashboard(s: s)))
      image.scale = 1
      let data = NSBitmapImageRep(cgImage: image.cgImage!).representation(
        using: .png, properties: [:])!
      try! data.write(to: URL(fileURLWithPath: "screen-" + String(i) + ".png"))
    }
  }
#endif
