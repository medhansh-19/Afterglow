import AppKit
import SwiftUI
import AfterglowCore

@main struct ColorLibraryCheck {
  @MainActor static func main() throws {
    let suite = "Afterglow.ColorChecks." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let library = GlowColorLibrary(defaults: defaults)
    let color = library.save(hex: "#55ffaa", name: "Sea glass")!
    _ = library.save(hex: "55FFAA", name: "Duplicate")
    precondition(library.colors.count == 1, "Duplicate RGB values must not create repeated swatches")
    let reloaded = GlowColorLibrary(defaults: defaults)
    precondition(reloaded.colors == [color], "Palette must persist across new instances")
    reloaded.remove(color)
    precondition(GlowColorLibrary(defaults: defaults).colors.isEmpty, "Swatch removal must persist")
    precondition(GlowColorLibrary.hex(from: Tint.resolve(color.hex)) == color.hex,
      "Removed swatches must not break colors stored in song scenes")
    print("PASS saved color, deduplication, reload, removal and independent scene color")
    if CommandLine.arguments.count > 1 {
      _ = NSApplication.shared
      _ = library.save(hex: "#8DAAFF", name: "Moonlight")
      _ = library.save(hex: "#FA9369", name: "Apricot")
      let view = GlowColorSelector(selection: .constant("#55FFAA"), albumColor: Theme.rose, library: library)
        .padding(26).frame(width: 540).background(Color(nsColor: .windowBackgroundColor))
        .environment(\.colorScheme, .dark)
      let host = NSHostingView(rootView: view)
      host.frame = NSRect(x: 0, y: 0, width: 540, height: 380)
      let window = NSWindow(contentRect: host.frame, styleMask: [.borderless], backing: .buffered, defer: false)
      window.contentView = host
      window.orderBack(nil)
      RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.15))
      host.layoutSubtreeIfNeeded()
      let bitmap = host.bitmapImageRepForCachingDisplay(in: host.bounds)!
      host.cacheDisplay(in: host.bounds, to: bitmap)
      try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
    }
  }
}
