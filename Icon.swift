import SwiftUI

@main struct Icon {
  @MainActor static func main() throws {
    let _ = NSApplication.shared
    let art = NSImage(contentsOfFile: "Packaging/Bat.png")!
    try FileManager.default.createDirectory(
      atPath: "Noctra.iconset", withIntermediateDirectories: true)
    for size in [16, 32, 128, 256, 512] {
      for scale in [1, 2] {
        let view = Image(nsImage: art).resizable().interpolation(.high).frame(
          width: 916, height: 916
        ).offset(y:24).frame(width: 1024, height: 1024)
        let renderer = ImageRenderer(content: view)
        renderer.scale = CGFloat(size * scale) / 1024
        let png = NSBitmapImageRep(cgImage: renderer.cgImage!).representation(
          using: .png, properties: [:])!
        try png.write(
          to: URL(
            fileURLWithPath: "Noctra.iconset/icon_\(size)x\(size)" + (scale == 1 ? "" : "@2x")
              + ".png"))
      }
    }
  }
}
