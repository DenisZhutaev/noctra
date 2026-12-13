import SwiftUI

struct Metrics: View {
  @ObservedObject var s: Session
  var compact: Bool
  func value(_ name: String, _ reading: Int?) -> some View {
    VStack(alignment: .leading, spacing: 4) {
      Text(name).font(.caption).foregroundStyle(.secondary)
      Text(reading.map { String($0) + " °C" } ?? "—").font(
        .system(size: compact ? 17 : 20, weight: .semibold, design: .rounded)
      ).monospacedDigit()
    }.frame(maxWidth: .infinity, alignment: .leading)
  }
  var body: some View {
    VStack(spacing: 10) {
      HStack(spacing: 14) {
        value("CPU", s.readings.cpu)
        value("GPU", s.readings.gpu)
        value(tr("Батарея"), s.readings.battery)
      }.help(
        s.economy && s.active && s.warning == 0
          ? tr("Замеры каждые 15 секунд без температурных оповещений")
          : tr("Максимум среди доступных датчиков каждой группы. Обновление каждые 5 секунд."))
      Divider()
      HStack {
        Label(tr("Вентиляторы"), systemImage: "fanblades")
        Spacer()
        Text(
          s.readings.fans.isEmpty
            ? "—" : s.readings.fans.map(String.init).joined(separator: " / ") + tr(" об/мин")
        ).monospacedDigit()
      }.font(.system(size: compact ? 12 : 13))
    }.padding(13).background(Color.primary.opacity(0.045), in: RoundedRectangle(cornerRadius: 13))
  }
}
