import AppKit

enum Bat {
  static let artwork: NSImage = {
    if let url = Bundle.main.url(forResource: "Noctra", withExtension: "icns"),
      let icon = NSImage(contentsOf: url)
    {
      return icon
    }
    #if DEBUG
      if let icon = NSImage(contentsOfFile: "Packaging/Noctra.icns") { return icon }
    #endif
    return template(true)
  }()

  @MainActor static func installDockIcon() {
    NSApp.applicationIconImage = artwork
    let tile = NSApp.dockTile
    let view = NSImageView(frame: NSRect(origin: .zero, size: tile.size))
    view.image = artwork
    view.imageScaling = .scaleProportionallyUpOrDown
    view.imageFrameStyle = .none
    view.autoresizingMask = [.width, .height]
    tile.contentView = view
    tile.display()
  }

  static func template(_ active: Bool) -> NSImage {
    let image = NSImage(size: NSSize(width: 21, height: 18), flipped: false) { rect in
      NSColor.black.set()
      let body = NSBezierPath()
      body.move(to: .init(x: 2, y: 14))
      body.curve(
        to: .init(x: 3, y: 17.5), controlPoint1: .init(x: 2, y: 15),
        controlPoint2: .init(x: 2.5, y: 17))
      body.line(to: .init(x: 7, y: 14.5))
      body.curve(
        to: .init(x: 14, y: 14.5), controlPoint1: .init(x: 9, y: 15.5),
        controlPoint2: .init(x: 12, y: 15.5))
      body.line(to: .init(x: 18, y: 17.5))
      body.curve(
        to: .init(x: 18, y: 11), controlPoint1: .init(x: 19.2, y: 16),
        controlPoint2: .init(x: 19.5, y: 13))
      body.curve(
        to: .init(x: 20.3, y: 4), controlPoint1: .init(x: 20.2, y: 10),
        controlPoint2: .init(x: 20.6, y: 6))
      body.curve(
        to: .init(x: 15, y: 3.5), controlPoint1: .init(x: 18, y: 6),
        controlPoint2: .init(x: 16.5, y: 5.5))
      body.curve(
        to: .init(x: 6, y: 3.5), controlPoint1: .init(x: 12, y: 5.3),
        controlPoint2: .init(x: 9, y: 5.3))
      body.curve(
        to: .init(x: 0.7, y: 4), controlPoint1: .init(x: 4.5, y: 5.5),
        controlPoint2: .init(x: 3, y: 6))
      body.curve(
        to: .init(x: 3, y: 11), controlPoint1: .init(x: 0.4, y: 6),
        controlPoint2: .init(x: 0.8, y: 10))
      body.curve(
        to: .init(x: 2, y: 14), controlPoint1: .init(x: 2.5, y: 12),
        controlPoint2: .init(x: 2, y: 13))
      body.close()
      body.fill()
      NSBezierPath(
        roundedRect: .init(x: 1, y: 0.5, width: 19, height: 1.75), xRadius: 0.9, yRadius: 0.9
      ).fill()
      guard let ctx = NSGraphicsContext.current?.cgContext else { return false }
      ctx.saveGState()
      ctx.setBlendMode(.clear)
      for x: CGFloat in [7.6, 13.4] {
        if active {
          ctx.fillEllipse(in: CGRect(x: x - 2.25, y: 8.45, width: 4.5, height: 4.5))
        } else {
          ctx.setLineWidth(1.55)
          ctx.setLineCap(.round)
          ctx.move(to: .init(x: x - 1.6, y: 10.7))
          ctx.addQuadCurve(to: .init(x: x + 1.6, y: 10.7), control: .init(x: x, y: 8.3))
          ctx.strokePath()
        }
      }
      ctx.restoreGState()
      if active {
        for x: CGFloat in [8.35, 12.65] { dot(x) }
      }
      return true
    }
    image.isTemplate = true
    return image
  }
  private static func dot(_ x: CGFloat) {
    NSBezierPath(ovalIn: NSRect(x: x - 0.9, y: 9.8, width: 1.8, height: 1.8)).fill()
  }
}
