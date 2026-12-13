import Charts
import SwiftUI

struct ScheduleView: View {
  @ObservedObject var s: Session
  @State private var jobs = [Job]()
  @State private var pid = ""
  @State private var loaded = false
  func time(_ title: String, _ value: Binding<Int>) -> some View {
    DatePicker(
      title,
      selection: Binding(
        get: {
          Calendar.current.date(
            bySettingHour: value.wrappedValue / 60, minute: value.wrappedValue % 60, second: 0,
            of: Date()) ?? Date()
        }, set: { value.wrappedValue = Daily.minute($0) }), displayedComponents: .hourAndMinute)
  }
  func pick(_ j: Job) {
    s.job = j
    s.mode = .task
    s.info = false
    s.result = nil
    s.showReport = false
  }
  func reload() {
    loaded = false
    Task {
      jobs = await Task.detached { Job.list() }.value
      loaded = true
    }
  }
  var body: some View {
    VStack(alignment: .leading, spacing: 14) {
      Text(tr("Разовый сеанс")).font(.headline)
      HStack {
        time(tr("До"), $s.untilMinute)
        Button(tr("Выбрать время")) {
          s.mode = .until
          s.info = false
          s.result = nil
          s.showReport = false
        }
        Spacer()
        Button(tr("Вернуть таймер")) {
          s.select(s.minutes)
          s.info = false
        }
      }
      Text(tr("Если время уже прошло, сеанс завершится завтра. Запуск с главного экрана.")).font(
        .callout
      ).foregroundStyle(.secondary)
      Divider()
      HStack {
        Text(tr("До завершения процесса")).font(.headline)
        Spacer()
        Button(tr("Обновить")) { reload() }.disabled(!loaded)
      }
      Text(
        tr(
          "Выбери команду Codex exec, Claude Code или Cursor в режиме -p, тесты pytest, Playwright или сборку xcodebuild, Gradle. Для других команд укажи PID."
        )
      ).font(.callout).foregroundStyle(.secondary)
      ScrollView {
        VStack(alignment: .leading) {
          if jobs.isEmpty { Text(loaded ? tr("Подходящих команд нет") : tr("Поиск…")) }
          ForEach(jobs) { j in Button(j.name + " · PID " + String(j.id)) { pick(j) } }
        }.frame(maxWidth: .infinity, alignment: .leading)
      }.frame(height: 65)
      HStack {
        TextField("PID", text: $pid).frame(width: 110)
        let n = Int32(pid) ?? 0
        let stamp = n > 1 && n != getpid() ? Job.identity(n) : nil
        Button(tr("Выбрать процесс")) {
          if let stamp { pick(Job(id: n, birth: stamp, name: "PID")) }
        }.disabled(stamp == nil)
      }
      Divider()
      Toggle(tr("Ежедневно блокировать экран и запускать сеанс"), isOn: $s.scheduled).disabled(
        !s.scheduled && (!s.lockEnabled || !s.serviceReady || s.fromMinute == s.toMinute))
      HStack {
        time(tr("С"), $s.fromMinute)
        time(tr("До"), $s.toMinute)
      }.disabled(s.scheduled)
      Text(
        tr(
          "Нужны открытая крышка, разблокированный экран и запущенная Noctra. Пропущенный запуск не повторяется."
        )
      ).font(.callout).foregroundStyle(.secondary)
    }.disabled(s.busy).onAppear { reload() }
  }
}
struct HistoryView: View {
  @ObservedObject var s: Session
  @State var events = false
  @State var clearing = false
  var body: some View {
    HStack {
      Picker("", selection: $events) {
        Text(tr("Сеансы")).tag(false)
        Text(tr("События")).tag(true)
      }.labelsHidden().pickerStyle(.segmented).frame(width: 200)
      Spacer()
      Button(tr("Экспорт диагностики")) { s.exportDiagnostics() }
      Button(tr("Очистить")) { clearing = true }.disabled(s.busy)
        .confirmationDialog(tr("Удалить все записи?"), isPresented: $clearing) {
          Button(tr("Удалить"), role: .destructive) { s.clearHistory() }
        }
    }
    if let msg = s.exportError { Text(msg) }
    ScrollView {
      LazyVStack(alignment: .leading, spacing: 12) {
        if events {
          ForEach(s.log.indices, id: \.self) { i in
            Text(s.log[i])
            Divider()
          }
        } else {
          if s.reports.isEmpty { Text(tr("Здесь появятся последние 50 сеансов.")) }
          ForEach(s.reports) { r in
            VStack(alignment: .leading, spacing: 8) {
              Text(r.start.formatted(date: .abbreviated, time: .shortened) + " · " + r.reason).font(
                .headline)
              Text(
                tr("Всего ") + Report.clock(r.duration) + tr(" · Крышка закрыта ≈ ")
                  + Report.clock(r.closedSeconds)
              ).monospacedDigit()
              if let a = r.initial, let b = r.final {
                Text(tr("Заряд ") + String(a) + "% → " + String(b) + "%")
              }
              if r.gaps > 0 { Text(tr("Наблюдение прерывалось")).foregroundStyle(.orange) }
              if let low = r.low, let high = r.high, let avg = r.average {
                Text(
                  tr("CPU · мин / сред / макс   ") + String(low) + " / " + String(avg) + " / "
                    + String(high) + " °C")
                if r.points.count > 1 {
                  Chart(r.points.indices, id: \.self) { i in
                    LineMark(
                      x: .value(
                        "min",
                        Double(i * r.stride) * Double(r.duration) / Double(max(1, r.count - 1)) / 60
                      ), y: .value("°C", r.points[i])
                    ).foregroundStyle(.purple)
                  }.chartXAxisLabel(tr("мин")).frame(height: 115)
                }
              }
            }.padding(14).frame(maxWidth: .infinity, alignment: .leading).background(
              .primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 12))
          }
        }
      }.frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}
extension Session {
  var actionLabel: String {
    switch mode {
    case .task: return tr("До завершения процесса")
    case .until: return tr("Включить до ") + Daily.label(untilMinute)
    case .schedule: return tr("По расписанию")
    case .timer: return ""
    }
  }
}
