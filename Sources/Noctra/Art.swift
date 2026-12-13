import SwiftUI

struct SceneArt: View {
  var body: some View {
    Canvas { c, s in
      c.scaleBy(x: s.width / 370, y: s.height / 460)
      func poly(_ hex: Int, _ p: [CGFloat]) {
        var path = Path()
        path.move(to: .init(x: p[0], y: p[1]))
        for i in stride(from: 2, to: p.count, by: 2) {
          path.addLine(to: .init(x: p[i], y: p[i + 1]))
        }
        path.closeSubpath()
        c.fill(
          path,
          with: .color(
            Color(
              red: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255,
              blue: Double(hex & 255) / 255)))
      }
      for (x, y) in [(306, 59), (207, 45), (49, 176), (251, 149), (336, 126), (122, 156)] {
        c.fill(Path(ellipseIn: CGRect(x: x, y: y, width: 2, height: 2)), with: .color(.white))
      }
      poly(0x65577d, [0, 221, 79, 259, 106, 250, 195, 282, 370, 208, 370, 320, 0, 320])
      poly(0x344964, [0, 248, 134, 281, 218, 292, 0, 300])
      poly(0x537899, [0, 286, 370, 286, 370, 372, 0, 372])
      for i in 0...5 {
        let x = CGFloat(61 + i * 7)
        let y = CGFloat(290 + i * 4)
        poly(0xe4b697, [x, y, 210 - x / 2, y, 210 - x / 2, y + 1, x, y + 1])
      }
      var light = Path()
      light.move(to: .init(x: 282, y: 202))
      light.addLine(to: .init(x: 0, y: 145))
      light.addLine(to: .init(x: 0, y: 275))
      light.closeSubpath()
      c.fill(
        light,
        with: .linearGradient(
          Gradient(colors: [.yellow.opacity(0), .yellow.opacity(0.65)]), startPoint: .zero,
          endPoint: .init(x: 282, y: 0)))
      poly(0xffdfb8, [271, 212, 292, 212, 301, 302, 260, 302])
      poly(0xcd8977, [285, 212, 292, 212, 301, 302, 287, 302])
      poly(0xffed94, [272, 196, 291, 196, 291, 212, 272, 212])
      poly(0x14283b, [263, 197, 282, 181, 300, 197])
      poly(0x14283b, [262, 209, 300, 209, 300, 215, 262, 215])
      for y: CGFloat in [230, 252, 274] {
        poly(0x172b42, [277, y, 282, y, 282, y + 10, 277, y + 10])
      }
      poly(0x182940, [0, 352, 214, 309, 247, 283, 318, 279, 370, 249, 370, 460, 0, 460])
      poly(0x102234, [0, 319, 87, 313, 152, 330, 286, 303, 370, 275, 370, 460, 0, 460])
    }.background(
      LinearGradient(
        colors: [
          Color(red: 0.07, green: 0.18, blue: 0.29), Color(red: 0.32, green: 0.39, blue: 0.58),
          .orange,
        ], startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.68)))
  }
}
